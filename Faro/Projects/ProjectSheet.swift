import SwiftUI
import UniformTypeIdentifiers

/// Edits a project's name, instructions, and knowledge documents. Reuses
/// `AttachmentExtractor` for the documents — same PDF/text extraction and
/// per-file character cap the composer's attachments already use.
struct ProjectSheet: View {
    @Bindable var project: Project

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @State private var showFileImporter = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("Name") {
                    TextField("Project name", text: $project.name)
                }

                Section {
                    TextEditor(text: $project.instructions)
                        .frame(minHeight: 100)
                        .font(.body)
                } header: {
                    Text("Instructions")
                } footer: {
                    Text("Added at the start of every conversation in the project.")
                }

                Section {
                    if project.documents.isEmpty {
                        Text("No documents yet.")
                            .font(.footnote)
                            .foregroundStyle(FaroColor.ash)
                    }
                    ForEach(project.documents) { document in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(document.fileName).lineLimit(1)
                            Text(documentCaption(for: document))
                                .font(.caption)
                                .foregroundStyle(FaroColor.ash)
                        }
                    }
                    .onDelete { offsets in
                        project.documents.remove(atOffsets: offsets)
                    }
                    Button("Add file") { showFileImporter = true }
                } header: {
                    Text("Knowledge")
                } footer: {
                    knowledgeFooter
                }
            }
            .scrollContentBackground(.hidden)
            .background(FaroColor.ink)
            .tint(FaroColor.lamp)
            .navigationTitle(project.name.isEmpty ? String(localized: "Project") : project.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            // Edits land on the project as they're made, so any way out —
            // a swipe down included — has to apply them.
            .onDisappear {
                try? modelContext.save()
                invalidateSessions()
            }
            .fileImporter(
                isPresented: $showFileImporter,
                allowedContentTypes: AttachmentExtractor.fileTypes,
                allowsMultipleSelection: true,
                onCompletion: handlePickedFiles
            )
            .alert(
                "Couldn't add the file",
                isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })
            ) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
        }
    }

    private func documentCaption(for document: ProjectDocument) -> String {
        let count = String(localized: "Characters: \(document.text.count.formatted())")
        return document.wasTruncated ? count + " · " + String(localized: "truncated") : count
    }

    private var knowledgeFooter: some View {
        let count = project.knowledgeCharacterCount
        let limit = Project.knowledgeCharacterLimit
        return Text("Characters: \(count.formatted()) of \(limit.formatted())")
            .foregroundStyle(count > limit ? FaroColor.error : FaroColor.ash)
    }

    private func handlePickedFiles(_ result: Result<[URL], Error>) {
        guard case .success(let urls) = result else { return }
        for url in urls {
            do {
                let extracted = try AttachmentExtractor.extractSecurityScoped(url)
                project.documents.append(
                    ProjectDocument(fileName: extracted.fileName, text: extracted.text, wasTruncated: extracted.wasTruncated)
                )
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    /// `InferenceEngine` bakes `instructions:` into the session at creation,
    /// so a project edit needs every member conversation's live session
    /// dropped — otherwise the next turn would still answer from the old
    /// instructions/knowledge.
    private func invalidateSessions() {
        let ids = project.conversations.map(\.id)
        Task {
            for id in ids {
                await InferenceEngine.shared.invalidateSession(conversationID: id)
            }
        }
    }
}
