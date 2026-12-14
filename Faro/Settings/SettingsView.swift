import SwiftUI
import SwiftData

/// Everything that configures the app, in one place. These used to be
/// three separate toolbar buttons across two different bars; the point of
/// this screen is that there is now one.
struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query private var conversations: [Conversation]

    @State private var destination: Destination?
    @State private var systemPrompt = AppSettings.defaultSystemPrompt
    @State private var pendingHistoryDeletion = false
    @State private var pendingReset = false

    private enum Destination: String, Identifiable {
        case models, voice, server, mcp, personalize, skills
        var id: String { rawValue }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("App") {
                    row(String(localized: "Manage models"), icon: "shippingbox", to: .models)
                    row(String(localized: "Voice"), icon: "waveform", to: .voice)
                    row(String(localized: "Local server"), icon: "network", to: .server)
                    row(String(localized: "MCP tools"), icon: "wrench.and.screwdriver", to: .mcp)
                    row(String(localized: "Personalization"), icon: "person.crop.circle", to: .personalize)
                    row(String(localized: "Skills"), icon: "sparkles", to: .skills)
                }

                Section {
                    TextField("How the model should reply", text: $systemPrompt, axis: .vertical)
                        .lineLimit(3...8)
                        .foregroundStyle(FaroColor.bone)
                } header: {
                    Text("Default instructions")
                } footer: {
                    Text("They apply to new conversations. Each conversation can change its own.")
                }

                Section {
                    Button("Delete conversation history", role: .destructive) {
                        pendingHistoryDeletion = true
                    }
                    .disabled(conversations.isEmpty)
                    Button("Reset Faro", role: .destructive) {
                        pendingReset = true
                    }
                } footer: {
                    Text("Everything happens on this device: none of this leaves it.")
                }

                // App Store guideline 5.1.1(i): the policy must be reachable in-app too.
                Section {
                    Link("Privacy policy", destination: URL(string: "https://github.com/PGSCOM/Faro/blob/master/PRIVACY.md")!)
                    Link("Support", destination: URL(string: "https://github.com/PGSCOM/Faro/issues")!)
                }
            }
            .scrollContentBackground(.hidden)
            .background(FaroColor.ink)
            .tint(FaroColor.lamp)
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
            // Written back on the way out rather than on every keystroke.
            .onDisappear { AppSettings.defaultSystemPrompt = systemPrompt }
            .sheet(item: $destination) { sheet(for: $0) }
            .confirmationDialog(
                "Delete all conversations?",
                isPresented: $pendingHistoryDeletion,
                titleVisibility: .visible
            ) {
                Button("Delete all", role: .destructive) { deleteHistory() }
                Button("Cancel", role: .cancel) { pendingHistoryDeletion = false }
            } message: {
                Text("Every conversation will be deleted. This can't be undone.")
            }
            .confirmationDialog("Reset Faro?", isPresented: $pendingReset, titleVisibility: .visible) {
                Button("Reset and delete models", role: .destructive) { reset(deletingModels: true) }
                Button("Reset and keep models", role: .destructive) { reset(deletingModels: false) }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Conversations, projects, MCP servers and settings will be deleted, as if the app were freshly installed. This can't be undone.")
            }
        }
    }

    private func row(_ title: String, icon: String, to target: Destination) -> some View {
        Button {
            destination = target
        } label: {
            HStack {
                Label(title, systemImage: icon)
                    .foregroundStyle(FaroColor.bone)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(FaroColor.ash)
            }
        }
    }

    /// Presented as sheets, not pushed: each of these views brings its own
    /// `NavigationStack` and close button, so pushing them would mean
    /// rewriting all four.
    @ViewBuilder private func sheet(for destination: Destination) -> some View {
        switch destination {
        case .models:
            // No conversation to retarget from here — picking one only sets
            // what the next new conversation starts with.
            ModelBrowserView(
                currentModelID: AppSettings.lastModelID,
                onSelect: { AppSettings.lastModelID = $0 }
            )
        case .voice:
            VoiceSettingsView()
        case .server:
            ServerPanelView()
        case .mcp:
            MCPServersView()
        case .personalize:
            PersonalizeView()
        case .skills:
            SkillsView()
        }
    }

    private func deleteHistory() {
        pendingHistoryDeletion = false
        // Read now: `@Query` and `@Environment` aren't meant to be read
        // after an `await`, once the view may have moved on.
        let doomed = conversations
        let context = modelContext
        Task {
            await ChatViewModel.prepareForDeletion(Set(doomed.map(\.id)))
            for conversation in doomed {
                context.delete(conversation)
            }
            try? context.save()
        }
    }

    private func reset(deletingModels: Bool) {
        // Cleared here too, or `onDisappear` would write the old one back.
        systemPrompt = ""
        let context = modelContext
        let close = dismiss
        Task {
            await AppReset.run(in: context, deletingModels: deletingModels)
            close()
        }
    }
}
