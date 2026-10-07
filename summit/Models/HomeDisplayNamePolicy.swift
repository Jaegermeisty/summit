import Foundation

enum HomeDisplayNamePolicy {
    static let characterLimit = 15

    static func normalized(_ name: String) -> String {
        let firstWord = name.trimmingCharacters(in: .whitespacesAndNewlines)
            .prefix { !$0.isWhitespace }
        return String(firstWord.prefix(characterLimit))
    }
}
