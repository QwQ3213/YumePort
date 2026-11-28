import Foundation

enum AppLanguage: String, CaseIterable, Identifiable {
    case system
    case simplifiedChinese = "zh-Hans"
    case traditionalChinese = "zh-Hant"
    case english = "en"
    case japanese = "ja"
    case russian = "ru"

    static let preferenceKey = "appLanguage"
    var id: Self { self }

    var locale: Locale {
        switch self {
        case .system:
            Locale(identifier: Bundle.main.preferredLocalizations.first ?? "en")
        default:
            Locale(identifier: rawValue)
        }
    }

    var nativeName: String {
        switch self {
        case .system: Self.system.text("System Default")
        case .simplifiedChinese: "简体中文"
        case .traditionalChinese: "繁體中文"
        case .english: "English"
        case .japanese: "日本語"
        case .russian: "Русский"
        }
    }

    func text(_ resource: LocalizedStringResource) -> String {
        var localized = resource
        localized.locale = locale
        return String(localized: localized)
    }

    static func text(_ resource: LocalizedStringResource) -> String {
        let preferred = UserDefaults.standard.string(forKey: preferenceKey).flatMap(Self.init(rawValue:))
        return (preferred ?? .system).text(resource)
    }
}
