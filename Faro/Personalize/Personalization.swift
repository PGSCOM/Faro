import Foundation

/// How the model's replies should read. `.normal` carries no instruction —
/// no reason to spend context telling the model to behave the default way.
enum ResponseStyle: String, CaseIterable, Hashable, Sendable {
    // Raw values stay Spanish: they are what UserDefaults and existing
    // conversations already store.
    case normal, concise = "conciso", explanatory = "explicativo", formal

    var label: String {
        switch self {
        case .normal: String(localized: "Normal")
        case .concise: String(localized: "Concise")
        case .explanatory: String(localized: "Explanatory")
        case .formal: String(localized: "Formal")
        }
    }

    var instruction: String {
        switch self {
        case .normal: ""
        case .concise: "Answer briefly and directly, without detours."
        case .explanatory: "Explain your reasoning step by step, in detail."
        case .formal: "Answer in a formal, professional register."
        }
    }
}

/// The user's profile, applied to every conversation's system prompt.
/// `UserDefaults`-backed like `AppSettings` — small strings, no SwiftData
/// model needed.
enum Personalization {
    private static let nameKey = "personalizeName"
    private static let contextKey = "personalizeContext"
    private static let preferencesKey = "personalizePreferences"
    private static let styleKey = "personalizeStyle"

    static var name: String {
        get { UserDefaults.standard.string(forKey: nameKey) ?? "" }
        set { UserDefaults.standard.set(newValue, forKey: nameKey) }
    }

    static var context: String {
        get { UserDefaults.standard.string(forKey: contextKey) ?? "" }
        set { UserDefaults.standard.set(newValue, forKey: contextKey) }
    }

    static var preferences: String {
        get { UserDefaults.standard.string(forKey: preferencesKey) ?? "" }
        set { UserDefaults.standard.set(newValue, forKey: preferencesKey) }
    }

    static var style: ResponseStyle {
        get { UserDefaults.standard.string(forKey: styleKey).flatMap(ResponseStyle.init) ?? .normal }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: styleKey) }
    }

    /// Prepended to the system prompt. Empty when nothing is filled in — a
    /// phone-sized model can't afford to pay context for a blank preamble.
    static func preamble(style: ResponseStyle) -> String {
        var lines: [String] = []
        if !name.isEmpty { lines.append("The user's name is \(name).") }
        if !context.isEmpty { lines.append("About the user: \(context)") }
        if !preferences.isEmpty { lines.append("Preferences: \(preferences)") }
        if !style.instruction.isEmpty { lines.append(style.instruction) }
        return lines.joined(separator: "\n")
    }
}
