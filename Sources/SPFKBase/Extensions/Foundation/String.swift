// Copyright Ryan Francesconi. All Rights Reserved. Revision History at https://github.com/ryanfrancesconi/spfk-base

import AudioToolbox
import Foundation
import SwiftExtensions

extension String {
    public static let nbsp: String = "\u{00A0}"

    /// A trailing ellipsis in the app's own language. German sets it off with a no-break space,
    /// as macOS does ("Sichern\u{00A0}…"); every other language attaches it.
    public static let ellipse: String = ellipse(forLocalization: Bundle.main.preferredLocalizations.first)

    static func ellipse(forLocalization localization: String?) -> String {
        localization?.hasPrefix("de") == true ? nbsp + "\u{2026}" : "\u{2026}"
    }

    /// True when the string ends in an ellipsis, in either form.
    public var hasTrailingEllipsis: Bool {
        hasSuffix("\u{2026}")
    }

    /// The string without a trailing ellipsis and the no-break space German puts before one.
    public var droppingTrailingEllipsis: String {
        guard hasTrailingEllipsis else { return self }
        var result = dropLast()
        if result.last == "\u{00A0}" { result = result.dropLast() }
        return String(result)
    }
}

extension String {
    /// Retains only ASCII alphanumerics, `+`, `-`, and `_`
    public func onlyASCIIAlphanumericsPlusMinusUnderscore() -> String {
        let okayChars = "abcdefghijklmnopqrstuvwxyz ABCDEFGHIJKLKMNOPQRSTUVWXYZ1234567890+-_"
        return only(charactersIn: okayChars)
    }

    /// Translate U+00A0 NO-BREAK SPACE to standard " "
    public func normalizedWhitespaces() -> String {
        removing(characters: Self.nbsp)
    }

    public var abbreviated: String {
        let input = onlyASCIIAlphanumericsPlusMinusUnderscore()
        let uppercaseLetters = input.only(.uppercaseLetters).prefix(4).string

        var output = ""

        if uppercaseLetters.count > 1 {
            output = uppercaseLetters

        } else if input.contains(" ") {
            let parts = input.components(separatedBy: " ")

            for i in 0 ..< parts.count {
                guard let letter = parts[i].first?.string else { continue }
                output += letter
            }

        } else if input.count > 1 {
            output = input.prefix(2).string
        }

        return output.uppercased()
    }
}

// MARK: - Character Filters

extension String {
    /// Splits a camelCase or PascalCase identifier into capitalized words, keeping acronyms whole.
    ///
    /// `theCamel` → `The Camel`, `ISOSpeedRatings` → `ISO Speed Ratings`, `baseURL` → `Base URL`,
    /// `FocalLenIn35mmFilm` → `Focal Len In 35mm Film`. A digit run splits from a word of two or
    /// more letters only, so `r128` stays `R128`.
    public var spacedTitleCased: String {
        let characters = Array(self)
        var words: [String] = []
        var word = ""

        for (index, character) in characters.enumerated() {
            if character.isWhitespace || character == "_" {
                if !word.isEmpty { words.append(word) }
                word = ""
                continue
            }

            if let previous = word.last {
                let next = index + 1 < characters.count ? characters[index + 1] : nil
                let startsWord = character.isUppercase && (previous.isLowercase || previous.isNumber)
                let endsAcronym = character.isUppercase && previous.isUppercase && next?.isLowercase == true
                let startsNumber = character.isNumber && previous.isLetter && word.count > 1

                if startsWord || endsAcronym || startsNumber {
                    words.append(word)
                    word = ""
                }
            }

            word.append(character)
        }

        if !word.isEmpty { words.append(word) }

        return words.map { $0.prefix(1).uppercased() + $0.dropFirst() }.joined(separator: " ")
    }

    /// Splits a `snake_case` identifier into its component words.
    ///
    /// Vision and SoundAnalysis both emit `snake_case` classification identifiers
    /// (`toaster_oven`, `dog_bark`). Whitespace counts as a separator too, so an identifier
    /// that has already been converted to spaced form decomposes the same way rather than
    /// coming back as a single word.
    ///
    /// E.g., `"toaster_oven"` → `["toaster", "oven"]`
    public var snakeCaseWords: [String] {
        split(whereSeparator: { $0 == "_" || $0.isWhitespace }).map(String.init)
    }

    /// Converts a `snake_case` identifier to title-cased display form.
    ///
    /// E.g., `"toaster_oven"` → `"Toaster Oven"`, `"dog_bark"` → `"Dog Bark"`
    ///
    /// Title casing applies the same particle rules as ``titleCased``, so
    /// `"bird_of_prey"` → `"Bird of Prey"`.
    public var snakeCaseToTitle: String {
        snakeCaseWords.joined(separator: " ").titleCased
    }

    /// Converts an ALL-CAPS string to title-cased display form, preserving hyphens and spaces.
    /// E.g., `"AIR-BLOW"` → `"Air-Blow"`, `"FOOD & DRINK"` → `"Food & Drink"`
    public var displayTitleCased: String {
        var result = ""
        var capitalizeNext = true
        for char in lowercased() {
            if char == "-" || char == " " {
                result.append(char)
                capitalizeNext = true
            } else if capitalizeNext {
                result.append(contentsOf: String(char).uppercased())
                capitalizeNext = false
            } else {
                result.append(char)
            }
        }
        return result
    }
}

// MARK: - Comparison

extension String {
    public func equalsIgnoringCase(_ string: String) -> Bool {
        caseInsensitiveCompare(string) == .orderedSame
    }

    public func standardCompare(with otherString: String, ascending: Bool = true) -> Bool {
        let comparisonResult = localizedStandardCompare(otherString)

        return ascending ?
            comparisonResult == .orderedAscending :
            comparisonResult == .orderedDescending
    }
}

// MARK: - Delimited Strings

extension StringProtocol {
    /// Splits a delimited string into elements.
    ///
    /// - Optionally, you can allow duplicates or allow empty elements.
    /// - Omits elements starting with a null character.
    public func splitDelimited(
        delimiter: String = ",",
        allowDuplicates: Bool = false
    ) -> [String] {
        var array = components(separatedBy: delimiter).map(\.trimmed)

        array = array.filter(\.isNotEmpty)

        return allowDuplicates ? array : array.localizedCaseInsensitiveRemovingDuplicates()
    }
}

extension StringProtocol {
    /// Convenience conversion
    public var auValue: AUValue? {
        AUValue(self)
    }

    // useful for xml parsing
    public var boolValue: Bool {
        lowercased() == "true" || self == "1"
    }
}

extension String {
    public var urlEncoded: String? {
        addingPercentEncoding(withAllowedCharacters: .urlAllowed)
    }

    public var urlQueryEncoded: String? {
        urlEncoded?.replacingOccurrences(of: "%20", with: "+")
    }
}

extension CharacterSet {
    /// as per RFC 3986
    public static let urlAllowed: CharacterSet = .alphanumerics.union(
        .init(charactersIn: "-._~")
    )
}
