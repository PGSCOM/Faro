import SwiftUI

struct GenerationSettingsSheet: View {
    @Bindable var conversation: Conversation
    let onDismiss: () -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextEditor(text: $conversation.systemPrompt)
                        .frame(minHeight: 100)
                        .font(.body)
                    Button("Use as default for new conversations") {
                        AppSettings.defaultSystemPrompt = conversation.systemPrompt
                    }
                    .font(.footnote)
                } header: {
                    Text("System prompt")
                } footer: {
                    Text("Applies from the next message in this conversation.")
                }

                Section {
                    Toggle("Customize generation", isOn: $conversation.useCustomGeneration)
                } footer: {
                    Text("The recommended values work well for most models.")
                }

                if conversation.useCustomGeneration {
                    Section("Advanced") {
                        LabeledSlider(title: String(localized: "Temperature"), value: $conversation.customTemperature, range: 0...2)
                        LabeledSlider(title: "Top-P", value: $conversation.customTopP, range: 0...1)
                        Stepper("Top-K: \(conversation.customTopK.formatted())", value: $conversation.customTopK, in: 0...200)
                        LabeledSlider(title: "Min-P", value: $conversation.customMinP, range: 0...1)
                        LabeledSlider(
                            title: String(localized: "Repetition penalty"),
                            value: $conversation.customRepetitionPenalty, range: 0...2
                        )
                        Stepper(
                            "Max tokens: \(conversation.customMaxTokens.formatted())",
                            value: $conversation.customMaxTokens, in: 64...8192, step: 64
                        )
                        Button("Restore recommended", role: .destructive) {
                            conversation.resetGenerationSettings()
                        }
                    }
                }
            }
            .navigationTitle("Generation")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            // Edits land on the conversation as they're made, so any way
            // out — a swipe down included — has to rebuild the session.
            .onDisappear(perform: onDismiss)
        }
    }
}

private struct LabeledSlider: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title)
                Spacer()
                Text(String(format: "%.2f", value))
                    .font(.system(.footnote, design: .monospaced))
                    .foregroundStyle(FaroColor.ash)
            }
            Slider(value: $value, in: range)
                .tint(FaroColor.lamp)
        }
    }
}
