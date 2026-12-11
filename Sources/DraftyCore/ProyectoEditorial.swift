import Foundation

public enum SourceOrigin: String, Codable, Hashable, Sendable {
    case web, computadora, drive, ejemplo
}

/// Offsets in UTF-16, shared by NSTextView and JavaScript.
public struct EditorialRange: Codable, Hashable, Sendable {
    public let start: Int
    public let end: Int

    public init(start: Int, end: Int) {
        self.start = start
        self.end = end
    }

    public func text(in value: String) -> String? {
        guard start >= 0, end > start, end <= value.utf16.count,
              let range = Range(NSRange(location: start, length: end - start), in: value) else { return nil }
        return String(value[range])
    }
}

public struct EditorialDocument: Codable, Equatable, Identifiable, Sendable {
    public let id: String
    public let title: String
    public let pages: [String]
    public let origin: SourceOrigin
    public let url: String?
    public let consultedAt: String?
    public let date: String?
    public let fact: String?
}

public enum DraftBlockKind: String, Codable, Sendable {
    case narrative, heading, quote, orderedList, unorderedList, figures, imagePlaceholder
}

public struct DraftBlock: Equatable, Sendable {
    public let paragraphIndex: Int
    public let kind: DraftBlockKind
    public let text: String
}

public extension Draft {
    var blocks: [DraftBlock] {
        paragraphs.enumerated().map { index, text in
            let kind: DraftBlockKind
            switch text {
            case _ where text.range(of: #"^#{1,3} "#, options: .regularExpression) != nil:
                kind = .heading
            case _ where text.hasPrefix("> "):
                kind = .quote
            case _ where text.split(separator: "\n").allSatisfy({
                $0.range(of: #"^!\s*[^|]+\|\s*.+$"#, options: .regularExpression) != nil
            }):
                kind = .figures
            case _ where text.range(of: #"^!\[[^\]\n]+\]$"#, options: .regularExpression) != nil:
                kind = .imagePlaceholder
            case _ where text.split(separator: "\n").allSatisfy({ $0.hasPrefix("- ") }):
                kind = .unorderedList
            case _ where text.split(separator: "\n").allSatisfy({
                $0.range(of: #"^\d+\. "#, options: .regularExpression) != nil
            }):
                kind = .orderedList
            default:
                kind = .narrative
            }
            return DraftBlock(paragraphIndex: index, kind: kind, text: text)
        }
    }
}

public struct DraftProject: Codable, Equatable, Sendable {
    public let version: Int
    public let title: String
    public let draft: Draft
    public let documents: [EditorialDocument]

    public init(title: String, draft: Draft, documents: [EditorialDocument] = []) {
        self.version = 1
        self.title = title
        self.draft = draft
        self.documents = documents
    }

    public enum Invalid: Error {
        case version, document, source
    }

    public func validate() throws {
        guard version == 1 else { throw Invalid.version }
        guard Set(documents.map(\.id)).count == documents.count,
              documents.allSatisfy({ !$0.id.isEmpty && !$0.pages.isEmpty }) else { throw Invalid.document }
        guard Set(draft.sources.map(\.id)).count == draft.sources.count else { throw Invalid.source }
        let byID = Dictionary(uniqueKeysWithValues: documents.map { ($0.id, $0) })
        for source in draft.sources {
            guard Citation.isValidID(source.id), source.page > 0 else { throw Invalid.source }
            if let docID = source.documentID {
                guard let doc = byID[docID], doc.pages.indices.contains(source.page - 1) else { throw Invalid.source }
                let page = doc.pages[source.page - 1]
                if let range = source.range {
                    guard range.text(in: page) == source.excerpt else { throw Invalid.source }
                } else {
                    guard !source.excerpt.isEmpty, page.contains(source.excerpt) else { throw Invalid.source }
                }
            } else if source.range != nil {
                throw Invalid.source
            }
        }
    }

    public static func load(from data: Data) throws -> Self {
        let project = try JSONDecoder().decode(Self.self, from: data)
        try project.validate()
        return project
    }

    public func archive() throws -> Data {
        try validate()
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(self)
    }
}
