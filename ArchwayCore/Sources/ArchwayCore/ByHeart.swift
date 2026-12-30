import Foundation

/// Learning a verse: every day more of its words shrink to their first letter.
public enum ByHeart {
    /// Days until only first letters are left.
    public static let steps = 6
    /// How long a look at the hidden words lasts.
    public static let look: TimeInterval = 60

    /// The text with some words as a first letter and a line. `step` 0 hides nothing, `steps` hides every word.
    public static func hide(_ text: String, step: Int) -> String {
        let words = parts(text)
        let hidden = hiddenWords(of: words.filter(\.isWord).count, step: step)
        var i = -1
        return words.map { part in
            guard part.isWord else { return part.text }
            i += 1
            return hidden.contains(i) ? part.text.prefix(1) + String(repeating: "_", count: part.text.count - 1) : part.text
        }.joined()
    }

    /// The same for a voice that reads the screen: "blank" where a word is hidden.
    public static func spoken(_ text: String, step: Int, blank: String) -> String {
        let words = parts(text)
        let hidden = hiddenWords(of: words.filter(\.isWord).count, step: step)
        var i = -1
        return words.map { part in
            guard part.isWord else { return part.text }
            i += 1
            return hidden.contains(i) && part.text.count > 1 ? blank : part.text
        }.joined()
    }

    /// Spread over the verse, and every step keeps what the step before has hidden.
    static func hiddenWords(of count: Int, step: Int) -> Set<Int> {
        guard count > 0, step > 0 else { return [] }
        // Walking in steps that share no divisor with the count visits every word once.
        var stride = max(1, Int(Double(count) * 0.618))
        while gcd(stride, count) != 1 { stride += 1 }
        let hide = min(count, Int((Double(count * step) / Double(steps)).rounded(.up)))
        return Set((0..<hide).map { ($0 * stride + count / 2) % count })
    }

    private static func gcd(_ a: Int, _ b: Int) -> Int { b == 0 ? a : gcd(b, a % b) }

    /// Words, with an apostrophe inside if they have one, and what stands between them.
    private static func parts(_ text: String) -> [(text: String, isWord: Bool)] {
        var parts: [(text: String, isWord: Bool)] = []
        let letters = Array(text)
        for (i, c) in letters.enumerated() {
            let inside = (c == "’" || c == "'") && i > 0 && i + 1 < letters.count && letters[i - 1].isLetter && letters[i + 1].isLetter
            let isWord = c.isLetter || inside
            if let last = parts.last, last.isWord == isWord { parts[parts.count - 1].text.append(c) } else { parts.append((String(c), isWord)) }
        }
        return parts
    }
}
