import SwiftUI

struct ModelBrowserView: View {
    let currentModelID: String
    let onSelect: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    private let coordinator = ModelDownloadCoordinator.shared
    @State private var query = ""
    @State private var results: [HuggingFaceSearchResult] = []
    @State private var isSearching = false
    @State private var searchError: String?
    @State private var downloaded: [ModelCacheStore.DownloadedModel] = []
    /// What each downloaded model can actually do, read straight off disk —
    /// keyed alongside `downloaded` so a model that doesn't admit reasoning
    /// or tools says so here too, not just before it's downloaded.
    @State private var capabilities: [String: ModelCapabilityProbe.Capabilities] = [:]
    @State private var pendingDeletion: ModelCacheStore.DownloadedModel?
    @State private var pendingDeleteAll = false
    @State private var appleIsAvailable = false

    private var downloadedIDs: Set<String> { Set(downloaded.map(\.id)) }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    AppleFoundationRow(
                        isSelected: currentModelID == AppleFoundationModel.id,
                        isAvailable: appleIsAvailable,
                        onSelect: { select(AppleFoundationModel.id) }
                    )
                } header: {
                    Text("System")
                } footer: {
                    Text(appleIsAvailable
                         ? String(localized: "Already on the device: takes no space and needs no download. Text only.")
                         : String(localized: "Requires Apple Intelligence to be turned on in Settings."))
                }

                Section {
                    if downloaded.isEmpty {
                        Text("No models downloaded yet.")
                            .font(.footnote)
                            .foregroundStyle(FaroColor.ash)
                    }
                    ForEach(downloaded) { model in
                        DownloadedModelRow(
                            title: displayName(for: model.id),
                            repoID: model.id,
                            sizeBytes: model.sizeBytes,
                            warnings: capabilities[model.id]?.warnings ?? [],
                            isSelected: model.id == currentModelID,
                            onSelect: { select(model.id) },
                            onDelete: { pendingDeletion = model }
                        )
                    }
                } header: {
                    Text("On this device")
                } footer: {
                    if !downloaded.isEmpty {
                        HStack {
                            Text("Storage used: \(totalDownloadedBytes.formatted(.byteCount(style: .memory)))")
                            Spacer(minLength: 8)
                            if downloaded.contains(where: { $0.id != currentModelID }) {
                                Button("Delete all") { pendingDeleteAll = true }
                                    .foregroundStyle(FaroColor.error)
                            }
                        }
                    }
                }

                Section("Browse families") {
                    ForEach(CuratedModel.families) { family in
                        NavigationLink {
                            familyModels(family)
                        } label: {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(family.title)
                                    .foregroundStyle(FaroColor.bone)
                                Text("Variants: \(family.models.count.formatted()) · Downloaded: \(downloadedCount(in: family).formatted())")
                                    .font(.caption)
                                    .foregroundStyle(FaroColor.ash)
                            }
                        }
                    }
                }

                Section("Search Hugging Face") {
                    TextField("Model name", text: $query)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    if isSearching {
                        ProgressView().tint(FaroColor.lamp)
                    } else if let searchError {
                        Text(searchError)
                            .font(.caption)
                            .foregroundStyle(FaroColor.error)
                    } else if !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, results.isEmpty {
                        Text("No results.")
                            .font(.footnote)
                            .foregroundStyle(FaroColor.ash)
                    }
                    ForEach(results) { result in
                        ModelRow(
                            id: result.id,
                            title: result.id,
                            subtitle: String(localized: "Downloads: \(result.downloads.formatted())"),
                            isSelected: result.id == currentModelID,
                            isDownloaded: downloadedIDs.contains(result.id),
                            coordinator: coordinator,
                            onSelect: { select(result.id) }
                        )
                    }
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(FaroColor.ink)
            .navigationTitle("Models")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
            // Re-scans on appear, and again when a download starts or
            // finishes — the only things that change what's on disk while
            // this list is open.
            .task(id: coordinator.status.isEmpty) { await refreshDownloaded() }
            .task { appleIsAvailable = AppleFoundationEngine.isAvailable }
            .task(id: query) { await runSearch() }
            .confirmationDialog(
                pendingDeletion.map { String(localized: "Delete \(displayName(for: $0.id))?") } ?? "",
                isPresented: Binding(
                    get: { pendingDeletion != nil },
                    set: { if !$0 { pendingDeletion = nil } }
                ),
                titleVisibility: .visible
            ) {
                Button("Delete from device", role: .destructive) {
                    if let model = pendingDeletion { delete(model.id) }
                    pendingDeletion = nil
                }
                Button("Cancel", role: .cancel) { pendingDeletion = nil }
            } message: {
                if let model = pendingDeletion {
                    Text("This frees \(model.sizeBytes.formatted(.byteCount(style: .memory))). You'll have to download it again to use it.")
                }
            }
            .confirmationDialog(
                "Delete all downloaded models?",
                isPresented: $pendingDeleteAll,
                titleVisibility: .visible
            ) {
                Button("Delete all", role: .destructive) { deleteAll() }
                Button("Cancel", role: .cancel) { pendingDeleteAll = false }
            } message: {
                Text(deletableBytes == totalDownloadedBytes
                     ? String(localized: "This frees \(deletableBytes.formatted(.byteCount(style: .memory))).")
                     : String(localized: "This frees \(deletableBytes.formatted(.byteCount(style: .memory))). The model in use is kept."))
            }
        }
    }

    private var totalDownloadedBytes: Int64 {
        downloaded.reduce(0) { $0 + $1.sizeBytes }
    }

    /// The model in use is never deleted — pulling its cache out from
    /// under a live conversation is the same rule the per-row delete
    /// already enforces.
    private var deletableBytes: Int64 {
        downloaded.filter { $0.id != currentModelID }.reduce(0) { $0 + $1.sizeBytes }
    }

    /// The cache listing walks every blob on disk to add up sizes, and
    /// reading each model's chat template can mean a ~1 MB file read, so
    /// both run off the main actor instead of on every redraw of this list.
    private func refreshDownloaded() async {
        let (models, caps) = await Task.detached(priority: .utility) {
            let models = ModelCacheStore.downloadedModels()
            var caps: [String: ModelCapabilityProbe.Capabilities] = [:]
            for model in models {
                caps[model.id] = ModelCapabilityProbe.onDisk(modelID: model.id)
            }
            return (models, caps)
        }.value
        downloaded = models
        capabilities = caps
    }

    private func runSearch() async {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            results = []
            searchError = nil
            isSearching = false
            return
        }
        try? await Task.sleep(for: .milliseconds(400))
        guard !Task.isCancelled else { return }
        isSearching = true
        searchError = nil
        do {
            results = try await HuggingFaceSearch.search(trimmed)
        } catch {
            guard !Task.isCancelled else { return }
            results = []
            searchError = error.localizedDescription
        }
        isSearching = false
    }

    private func displayName(for id: String) -> String {
        CuratedModel.all.first { $0.id == id }?.displayName ?? id
    }

    private func downloadedCount(in family: CuratedModel.Family) -> Int {
        family.models.filter { downloadedIDs.contains($0.id) }.count
    }

    private func familyModels(_ family: CuratedModel.Family) -> some View {
        List {
            Section {
                ForEach(family.models) { model in
                    ModelRow(
                        id: model.id,
                        title: model.displayName,
                        subtitle: subtitle(for: model),
                        isSelected: model.id == currentModelID,
                        isDownloaded: downloadedIDs.contains(model.id),
                        coordinator: coordinator,
                        onSelect: { select(model.id) }
                    )
                }
            } footer: {
                Text("Sizes are file sizes. Actual memory use also depends on the context and the generation.")
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(FaroColor.ink)
        .navigationTitle(family.title)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func subtitle(for model: CuratedModel) -> String {
        var parts = [String(format: "%.1f GB", model.approxSizeGB)]
        if model.isVision { parts.append(String(localized: "Vision")) }
        if model.supportsReasoning { parts.append(String(localized: "Reasoning")) }
        if model.isRecommended { parts.append(String(localized: "Recommended")) }
        return parts.joined(separator: " · ")
    }

    private func select(_ id: String) {
        onSelect(id)
        dismiss()
    }

    private func deleteAll() {
        pendingDeleteAll = false
        for model in downloaded where model.id != currentModelID {
            delete(model.id)
        }
    }

    private func delete(_ id: String) {
        try? ModelCacheStore.delete(id)
        Task {
            await InferenceEngine.shared.evictContainer(modelID: id)
            await refreshDownloaded()
        }
    }
}

private struct DownloadedModelRow: View {
    let title: String
    let repoID: String
    let sizeBytes: Int64
    let warnings: [String]
    let isSelected: Bool
    let onSelect: () -> Void
    let onDelete: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Button(action: onSelect) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .foregroundStyle(FaroColor.bone)
                        .lineLimit(1)
                    Text(subtitle)
                        .font(.system(.caption2, design: .monospaced))
                        .foregroundStyle(FaroColor.ash)
                        .lineLimit(1)
                    if let capitalizedWarning {
                        Text(capitalizedWarning)
                            .font(.caption2)
                            .foregroundStyle(FaroColor.lamp)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)
            .disabled(isSelected)

            if isSelected {
                Image(systemName: "checkmark")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(FaroColor.lamp)
            } else {
                // Deleting the model in use would pull the cache out from
                // under a live conversation, so that's the only state
                // without a delete action.
                Button(action: onDelete) {
                    Image(systemName: "trash")
                        .foregroundStyle(FaroColor.error)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Delete \(title)")
            }
        }
    }

    /// The display name can already be the repo id (anything outside the
    /// curated list), so don't print it twice.
    private var subtitle: String {
        let size = sizeBytes.formatted(.byteCount(style: .memory))
        return title == repoID ? size : "\(size) · \(repoID)"
    }

    private var capitalizedWarning: String? {
        guard !warnings.isEmpty else { return nil }
        let joined = warnings.joined(separator: " · ")
        return joined.prefix(1).uppercased() + joined.dropFirst()
    }
}

private struct ModelRow: View {
    let id: String
    let title: String
    let subtitle: String
    let isSelected: Bool
    let isDownloaded: Bool
    let coordinator: ModelDownloadCoordinator
    let onSelect: () -> Void

    var body: some View {
        // Only the cancel button gets pulled out as its own tap target —
        // everything else (including the download arrow / checkmark /
        // "Usar") stays inside the row-wide button, same as before the
        // cancel button existed. Nesting a real button inside another
        // button's label is what actually breaks tapping in SwiftUI, not
        // having a wide tappable row.
        HStack(spacing: 12) {
            Button(action: primaryAction) {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(title)
                            .foregroundStyle(FaroColor.bone)
                            .lineLimit(1)
                        Text(subtitle)
                            .font(.caption)
                            .foregroundStyle(FaroColor.ash)
                        if let status = coordinator.status[id] {
                            Text(ModelLoadStatusFormatter.line(status))
                                .font(.system(.caption2, design: .monospaced))
                                .foregroundStyle(FaroColor.ash)
                        }
                        if let warning = coordinator.warnings[id] {
                            Text(warning)
                                .font(.caption2)
                                .foregroundStyle(FaroColor.lamp)
                        }
                        if let error = coordinator.errors[id] {
                            Text(error)
                                .font(.caption2)
                                .foregroundStyle(FaroColor.error)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    trailing
                }
            }
            .buttonStyle(.plain)

            if !isSelected, coordinator.status[id] != nil {
                Button {
                    coordinator.cancel(id: id)
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(FaroColor.ash)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Cancel download of \(title)")
            }
        }
    }

    @ViewBuilder private var trailing: some View {
        if isSelected {
            Image(systemName: "checkmark")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(FaroColor.lamp)
        } else if let status = coordinator.status[id] {
            ProgressView(value: status.fraction)
                .frame(width: 56)
                .tint(FaroColor.lamp)
        } else if isDownloaded {
            Text("Use")
                .font(.caption.weight(.medium))
                .foregroundStyle(FaroColor.lamp)
        } else {
            Image(systemName: "arrow.down")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(FaroColor.ash)
        }
    }

    private func primaryAction() {
        guard !isSelected else { return }
        if isDownloaded {
            onSelect()
        } else if coordinator.status[id] == nil {
            coordinator.download(id: id)
        }
    }
}


/// Apple's model has no size, no download and no progress — every other
/// row's chrome would be a lie here, so it gets its own plain row.
private struct AppleFoundationRow: View {
    let isSelected: Bool
    let isAvailable: Bool
    let onSelect: () -> Void

    var body: some View {
        Button(action: onSelect) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(AppleFoundationModel.displayName)
                        .foregroundStyle(isAvailable ? FaroColor.bone : FaroColor.ash)
                    Text(isAvailable ? String(localized: "Apple's on-device model") : String(localized: "Apple Intelligence is turned off"))
                        .font(.caption)
                        .foregroundStyle(FaroColor.ash)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(FaroColor.lamp)
                } else if isAvailable {
                    Text("Use")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(FaroColor.lamp)
                }
            }
        }
        .buttonStyle(.plain)
        .disabled(!isAvailable || isSelected)
    }
}
