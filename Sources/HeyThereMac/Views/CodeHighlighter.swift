import MarkdownUI
import SwiftUI

struct CodeHighlighter: CodeSyntaxHighlighter {
    private let theme: CodeThemeColors

    init(isDark: Bool) {
        self.theme = isDark ? .dark : .light
    }

    func highlightCode(_ code: String, language: String?) -> Text {
        guard let language = language?.lowercased(), !language.isEmpty else {
            return Text(code)
                .foregroundColor(theme.plain)
        }

        let tokens = tokenize(code, language: language)
        let textElements = tokens.map { token in
            Text(token.value).foregroundColor(color(for: token.kind))
        }
        return balancedConcatenate(textElements) ?? Text("")
    }

    private func balancedConcatenate(_ texts: [Text]) -> Text? {
        guard !texts.isEmpty else { return nil }
        if texts.count == 1 { return texts[0] }
        if texts.count == 2 { return texts[0] + texts[1] }
        let mid = texts.count / 2
        let left = balancedConcatenate(Array(texts[..<mid]))!
        let right = balancedConcatenate(Array(texts[mid...]))!
        return left + right
    }

    private func color(for kind: TokenKind) -> Color {
        switch kind {
        case .keyword: return theme.keyword
        case .string: return theme.string
        case .comment: return theme.comment
        case .number: return theme.number
        case .type: return theme.type
        case .function: return theme.function
        case .property: return theme.property
        case .operator_: return theme.operator_
        case .plain: return theme.plain
        }
    }
}

private enum TokenKind {
    case keyword, string, comment, number, type, function, property, operator_, plain
}

private struct Token {
    let value: String
    let kind: TokenKind
}

private struct CodeThemeColors {
    let keyword: Color
    let string: Color
    let comment: Color
    let number: Color
    let type: Color
    let function: Color
    let property: Color
    let operator_: Color
    let plain: Color

    static let dark = CodeThemeColors(
        keyword: Color(red: 0.78, green: 0.46, blue: 0.82),
        string: Color(red: 0.87, green: 0.54, blue: 0.44),
        comment: Color(red: 0.45, green: 0.50, blue: 0.55),
        number: Color(red: 0.82, green: 0.77, blue: 0.55),
        type: Color(red: 0.35, green: 0.78, blue: 0.82),
        function: Color(red: 0.47, green: 0.68, blue: 0.87),
        property: Color(red: 0.47, green: 0.68, blue: 0.87),
        operator_: Color(red: 0.78, green: 0.46, blue: 0.82),
        plain: Color(red: 0.84, green: 0.85, blue: 0.87)
    )

    static let light = CodeThemeColors(
        keyword: Color(red: 0.61, green: 0.24, blue: 0.65),
        string: Color(red: 0.76, green: 0.27, blue: 0.20),
        comment: Color(red: 0.40, green: 0.46, blue: 0.51),
        number: Color(red: 0.09, green: 0.36, blue: 0.73),
        type: Color(red: 0.15, green: 0.54, blue: 0.55),
        function: Color(red: 0.47, green: 0.31, blue: 0.71),
        property: Color(red: 0.47, green: 0.31, blue: 0.71),
        operator_: Color(red: 0.61, green: 0.24, blue: 0.65),
        plain: Color(red: 0.15, green: 0.16, blue: 0.18)
    )
}

// MARK: - Keyword maps

private let keywordsMap: [String: Set<String>] = [
    "swift": [
        "import", "func", "var", "let", "struct", "class", "enum", "protocol", "extension",
        "if", "else", "guard", "switch", "case", "default", "for", "while", "repeat",
        "return", "throw", "throws", "try", "catch", "do", "in", "where", "as", "is",
        "self", "Self", "super", "init", "deinit", "nil", "true", "false",
        "public", "private", "internal", "fileprivate", "open", "static", "final",
        "override", "mutating", "nonmutating", "lazy", "weak", "unowned",
        "typealias", "associatedtype", "some", "any", "async", "await", "actor",
        "@State", "@Binding", "@Published", "@ObservedObject", "@StateObject", "@Environment",
    ],
    "javascript": [
        "const", "let", "var", "function", "return", "if", "else", "for", "while",
        "do", "switch", "case", "default", "break", "continue", "new", "this",
        "class", "extends", "super", "import", "export", "from", "async", "await",
        "try", "catch", "finally", "throw", "typeof", "instanceof", "in", "of",
        "true", "false", "null", "undefined", "yield", "delete", "void", "with",
    ],
    "typescript": [
        "const", "let", "var", "function", "return", "if", "else", "for", "while",
        "do", "switch", "case", "default", "break", "continue", "new", "this",
        "class", "extends", "super", "import", "export", "from", "async", "await",
        "try", "catch", "finally", "throw", "typeof", "instanceof", "in", "of",
        "true", "false", "null", "undefined", "type", "interface", "enum",
        "implements", "namespace", "abstract", "as", "is", "keyof", "readonly",
        "declare", "module", "require", "yield",
    ],
    "python": [
        "def", "class", "return", "if", "elif", "else", "for", "while", "break",
        "continue", "import", "from", "as", "try", "except", "finally", "raise",
        "with", "yield", "lambda", "pass", "del", "global", "nonlocal", "assert",
        "True", "False", "None", "and", "or", "not", "in", "is", "async", "await",
    ],
    "rust": [
        "fn", "let", "mut", "const", "static", "struct", "enum", "impl", "trait",
        "pub", "use", "mod", "crate", "self", "super", "if", "else", "match", "for",
        "while", "loop", "break", "continue", "return", "as", "in", "where", "ref",
        "move", "async", "await", "unsafe", "extern", "type", "dyn", "true", "false",
    ],
    "go": [
        "func", "var", "const", "type", "struct", "interface", "map", "chan",
        "if", "else", "for", "range", "switch", "case", "default", "break", "continue",
        "return", "go", "defer", "select", "package", "import", "true", "false", "nil",
    ],
    "ruby": [
        "def", "class", "module", "end", "if", "elsif", "else", "unless", "while",
        "until", "for", "do", "begin", "rescue", "ensure", "raise", "return", "yield",
        "block_given?", "self", "super", "true", "false", "nil", "and", "or", "not",
        "in", "then", "require", "include", "extend", "attr_accessor", "attr_reader",
    ],
    "cpp": [
        "int", "float", "double", "char", "void", "bool", "long", "short", "unsigned",
        "signed", "const", "static", "extern", "auto", "register", "volatile",
        "if", "else", "for", "while", "do", "switch", "case", "default", "break",
        "continue", "return", "goto", "struct", "class", "enum", "union", "typedef",
        "namespace", "using", "template", "typename", "virtual", "override", "final",
        "public", "private", "protected", "new", "delete", "throw", "try", "catch",
        "true", "false", "nullptr", "this", "include", "define", "ifdef", "ifndef",
    ],
    "java": [
        "public", "private", "protected", "static", "final", "abstract", "class",
        "interface", "extends", "implements", "new", "this", "super", "return",
        "if", "else", "for", "while", "do", "switch", "case", "default", "break",
        "continue", "try", "catch", "finally", "throw", "throws", "import", "package",
        "void", "int", "long", "float", "double", "boolean", "char", "byte", "short",
        "true", "false", "null", "instanceof", "enum", "synchronized", "volatile",
    ],
]

private let typePatterns: Set<String> = [
    "String", "Int", "Double", "Float", "Bool", "Array", "Dictionary", "Set", "Optional",
    "View", "Text", "Image", "Color", "Button", "VStack", "HStack", "ZStack", "List",
    "Promise", "Observable", "Result", "Error", "URL", "Data", "Date",
    "NSView", "NSViewController", "NSObject", "NSWindow",
]

private func tokenize(_ code: String, language: String) -> [Token] {
    let keywords = keywordsMap[language] ?? keywordsMap["javascript"] ?? []

    var tokens: [Token] = []
    var remaining = code[code.startIndex...]

    while !remaining.isEmpty {
        // Single-line comment
        if remaining.hasPrefix("//") || (language == "python" && remaining.hasPrefix("#")) {
            if let end = remaining.firstIndex(of: "\n") {
                tokens.append(
                    Token(value: String(remaining[remaining.startIndex..<end]), kind: .comment))
                remaining = remaining[end...]
            } else {
                tokens.append(Token(value: String(remaining), kind: .comment))
                remaining = remaining[remaining.endIndex...]
            }
            continue
        }

        // Multi-line comment
        if remaining.hasPrefix("/*") {
            if let end = remaining.range(of: "*/") {
                let commentEnd = end.upperBound
                tokens.append(
                    Token(
                        value: String(remaining[remaining.startIndex..<commentEnd]), kind: .comment))
                remaining = remaining[commentEnd...]
            } else {
                tokens.append(Token(value: String(remaining), kind: .comment))
                remaining = remaining[remaining.endIndex...]
            }
            continue
        }

        // Strings (double or single quoted)
        if remaining.first == "\"" || remaining.first == "'" {
            let quote = remaining.first!
            var i = remaining.index(after: remaining.startIndex)
            while i < remaining.endIndex {
                if remaining[i] == "\\" {
                    i = remaining.index(after: i)
                    if i < remaining.endIndex {
                        i = remaining.index(after: i)
                    }
                } else if remaining[i] == quote {
                    i = remaining.index(after: i)
                    break
                } else {
                    i = remaining.index(after: i)
                }
            }
            tokens.append(
                Token(value: String(remaining[remaining.startIndex..<i]), kind: .string))
            remaining = remaining[i...]
            continue
        }

        // Backtick strings (JS template literals)
        if remaining.first == "`" {
            var i = remaining.index(after: remaining.startIndex)
            while i < remaining.endIndex {
                if remaining[i] == "\\" {
                    i = remaining.index(after: i)
                    if i < remaining.endIndex { i = remaining.index(after: i) }
                } else if remaining[i] == "`" {
                    i = remaining.index(after: i)
                    break
                } else {
                    i = remaining.index(after: i)
                }
            }
            tokens.append(
                Token(value: String(remaining[remaining.startIndex..<i]), kind: .string))
            remaining = remaining[i...]
            continue
        }

        // Numbers
        if let first = remaining.first, first.isNumber || (first == "." && remaining.count > 1) {
            var i = remaining.startIndex
            if first == "0" && remaining.count > 1 {
                let next = remaining[remaining.index(after: remaining.startIndex)]
                if next == "x" || next == "X" || next == "b" || next == "B" || next == "o"
                    || next == "O"
                {
                    i =
                        remaining.index(i, offsetBy: 2, limitedBy: remaining.endIndex)
                        ?? remaining.endIndex
                }
            }
            while i < remaining.endIndex
                && (remaining[i].isHexDigit || remaining[i] == "." || remaining[i] == "_"
                    || remaining[i] == "e" || remaining[i] == "E")
            {
                i = remaining.index(after: i)
            }
            if i > remaining.startIndex && remaining[remaining.startIndex].isNumber {
                tokens.append(
                    Token(value: String(remaining[remaining.startIndex..<i]), kind: .number))
                remaining = remaining[i...]
                continue
            }
        }

        // Words (identifiers/keywords)
        if let first = remaining.first, first.isLetter || first == "_" || first == "@" {
            var i = remaining.startIndex
            if first == "@" {
                i = remaining.index(after: i)
            }
            while i < remaining.endIndex
                && (remaining[i].isLetter || remaining[i].isNumber || remaining[i] == "_"
                    || remaining[i] == "?")
            {
                i = remaining.index(after: i)
            }
            let word = String(remaining[remaining.startIndex..<i])
            if keywords.contains(word) {
                tokens.append(Token(value: word, kind: .keyword))
            } else if typePatterns.contains(word)
                || (word.first?.isUppercase == true && word.count > 1)
            {
                tokens.append(Token(value: word, kind: .type))
            } else if i < remaining.endIndex && remaining[i] == "(" {
                tokens.append(Token(value: word, kind: .function))
            } else {
                tokens.append(Token(value: word, kind: .plain))
            }
            remaining = remaining[i...]
            continue
        }

        // Operators
        if let first = remaining.first, "+-*/%=<>!&|^~?:".contains(first) {
            var i = remaining.index(after: remaining.startIndex)
            while i < remaining.endIndex && "+-*/%=<>!&|^~?:".contains(remaining[i]) {
                i = remaining.index(after: i)
            }
            tokens.append(
                Token(value: String(remaining[remaining.startIndex..<i]), kind: .operator_))
            remaining = remaining[i...]
            continue
        }

        // Anything else (whitespace, punctuation)
        tokens.append(Token(value: String(remaining.first!), kind: .plain))
        remaining = remaining[remaining.index(after: remaining.startIndex)...]
    }

    return tokens
}

extension CodeSyntaxHighlighter where Self == CodeHighlighter {
    static func codeHighlighter(isDark: Bool) -> Self {
        CodeHighlighter(isDark: isDark)
    }
}
