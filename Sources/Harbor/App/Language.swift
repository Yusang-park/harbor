import Foundation

/// The language of Harbor's screens. Changing it opens Harbor again, since every session stays on tmux.
enum Language: String, Codable, CaseIterable {
    case english, korean

    /// Read once at launch from the settings.
    static var current = system
    static var system: Language { Locale.preferredLanguages.first?.hasPrefix("ko") == true ? .korean : .english }

    /// Each language is named in its own words.
    var title: String { self == .korean ? "한국어" : "English" }
    var locale: Locale { Locale(identifier: self == .korean ? "ko_KR" : "en_US") }
    /// The language automation reports are written in.
    var reportLanguage: String { self == .korean ? "Korean" : "English" }
}
