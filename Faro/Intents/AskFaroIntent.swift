import AppIntents
import Foundation
import MLXLMCommon

/// ponytail: runs with the app opened (`openAppWhenRun`). MLX generation
/// on anything past a tiny model can run well past the execution window
/// background App Intents get, so it's more honest to bring the app
/// forward than to risk Siri silently killing a mid-size model mid-reply.
struct AskFaroIntent: AppIntent {
    // Computed, not stored: a `static var` holding a literal is flagged
    // under Swift 6 strict concurrency as unsynchronized global mutable
    // state, even though it never actually changes.
    static var title: LocalizedStringResource { "Ask Faro" }
    static var description: IntentDescription {
        IntentDescription("Sends a question to an AI model running on this device, offline.")
    }
    static var openAppWhenRun: Bool { true }

    @Parameter(title: "Question")
    var prompt: String

    @Parameter(title: "Model")
    var modelID: String?

    @Parameter(title: "System instructions")
    var systemPrompt: String?

    static var parameterSummary: some ParameterSummary {
        Summary("Ask Faro: \(\.$prompt)")
    }

    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
        let resolvedModel = (modelID?.isEmpty == false) ? modelID! : DefaultModel.repoID
        let requestID = UUID()
        var answer = ""
        var splitter = ThinkTagSplitter()

        // Siri is "the model talking to you" — apply the same profile the
        // in-app chat does.
        let preamble = Personalization.preamble(style: Personalization.style)
        let effectiveSystemPrompt = [preamble, systemPrompt ?? ""].filter { !$0.isEmpty }.joined(separator: "\n\n")

        do {
            let stream = try await InferenceEngine.shared.streamResponse(
                conversationID: requestID,
                modelID: resolvedModel,
                systemPrompt: effectiveSystemPrompt,
                history: [],
                settings: .recommended,
                // Siri waits in silence while the model reasons, and would
                // throw the reasoning away anyway.
                enableThinking: false,
                prompt: prompt
            )
            for try await generation in stream {
                // Siri would otherwise read the model's reasoning out loud.
                guard case .chunk(let piece) = generation else { continue }
                let delta = splitter.consume(piece)
                if delta.contentWasReasoning {
                    // Drop only what leaked since the last block boundary —
                    // not the whole answer, which can also hold real text an
                    // earlier *explicit* block already vouched for (see
                    // `Delta.reclaimedContentLength`).
                    let cut = answer.index(answer.endIndex, offsetBy: -delta.reclaimedContentLength)
                    answer = String(answer[..<cut])
                }
                answer += delta.content
            }
            answer += splitter.finish().content
        } catch {
            await InferenceEngine.shared.invalidateSession(conversationID: requestID)
            throw error
        }

        await InferenceEngine.shared.invalidateSession(conversationID: requestID)
        return .result(value: answer, dialog: IntentDialog(stringLiteral: answer))
    }
}

struct FaroShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: AskFaroIntent(),
            phrases: [
                // Translations live in <lang>.lproj/AppShortcuts.strings.
                "Ask \(.applicationName)",
                "Ask \(.applicationName) a question"
            ],
            shortTitle: "Ask",
            systemImageName: "sparkles"
        )
    }
}
