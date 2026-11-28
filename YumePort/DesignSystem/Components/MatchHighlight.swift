import SwiftUI

// Adapted from Saivion Hayes's SwiftPieces MatchHighlight (revision 2f01b839).
// The license and copyright notice are in Resources/SwiftPieces-LICENSE.txt.

struct MatchHighlight: View {
    let title: String
    let query: String

    @Environment(\.locale) private var locale

    var body: some View {
        Text(markedTitle)
            .font(.system(size: 13, weight: .semibold))
            .accessibilityLabel(title)
    }

    static func matches(_ title: String, query: String, locale: Locale) -> Bool {
        let words = queryWords(query, locale: locale)
        return words.allSatisfy { word in
            title.indices.contains { prefixEnd(of: title[$0...], folded: word, locale: locale) != nil }
        }
    }

    private var markedTitle: AttributedString {
        var result = AttributedString(title)
        let words = Self.queryWords(query, locale: locale).sorted { $0.count > $1.count }
        guard !words.isEmpty else { return result }

        var next = title.startIndex
        for start in title.indices where start >= next {
            guard let end = words.lazy.compactMap({
                Self.prefixEnd(of: title[start...], folded: $0, locale: locale)
            }).first,
                let lower = AttributedString.Index(start, within: result),
                let upper = AttributedString.Index(end, within: result)
            else { continue }
            result[lower..<upper].backgroundColor = YumePalette.artworkText.opacity(0.21)
            result[lower..<upper].foregroundColor = YumePalette.artworkText
            next = end
        }
        return result
    }

    private static func queryWords(_ query: String, locale: Locale) -> [String] {
        query.split { $0.isWhitespace || $0.isPunctuation }
            .map { fold($0, locale: locale) }
            .filter { !$0.isEmpty }
    }

    private static func fold(_ value: some StringProtocol, locale: Locale) -> String {
        value.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: locale)
    }

    private static func prefixEnd(of text: Substring, folded: String, locale: Locale) -> String.Index? {
        var end = text.startIndex
        while end < text.endIndex {
            end = text.index(after: end)
            let head = fold(text[..<end], locale: locale)
            if head == folded { return end }
            if !folded.hasPrefix(head) { return nil }
        }
        return nil
    }
}
