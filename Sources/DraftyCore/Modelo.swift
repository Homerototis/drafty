import Foundation

/// Fragmento de un documento del expediente. El `id` es estable y es lo que
/// viaja dentro del token de cita.
public struct Source: Identifiable, Equatable, Hashable, Codable, Sendable {
    public let id: String
    public var title: String
    public var page: Int
    public var excerpt: String

    public var origin: SourceOrigin?
    public var url: String?
    public var consultedAt: String?
    public var documentID: String?
    public var range: EditorialRange?

    public init(
        id: String, title: String, page: Int, excerpt: String,
        origin: SourceOrigin? = nil, url: String? = nil, consultedAt: String? = nil,
        documentID: String? = nil, range: EditorialRange? = nil
    ) {
        self.id = id
        self.title = title
        self.page = page
        self.excerpt = excerpt
        self.origin = origin
        self.url = url
        self.consultedAt = consultedAt
        self.documentID = documentID
        self.range = range
    }
}

/// Foto del borrador: el texto tal como lo escribió el usuario, con sus
/// tokens, y las fuentes disponibles.
public struct Draft: Codable, Equatable, Sendable {
    public var text: String
    public var sources: [Source]

    public init(text: String, sources: [Source]) {
        self.text = text
        self.sources = sources
    }

    public func source(id: String) -> Source? {
        sources.first { $0.id == id }
    }

    /// Párrafos separados por una línea en blanco, numerados desde 0.
    public var paragraphs: [String] {
        var result: [String] = []
        var current: [Substring] = []
        let normalized = text.replacingOccurrences(of: "\r\n", with: "\n")
        for line in normalized.split(separator: "\n", omittingEmptySubsequences: false) {
            if line.allSatisfy({ $0 == " " || $0 == "\t" }) {
                if !current.isEmpty {
                    result.append(current.joined(separator: "\n"))
                    current = []
                }
            } else {
                current.append(line)
            }
        }
        if !current.isEmpty {
            result.append(current.joined(separator: "\n"))
        }
        return result
    }
}

/// Hecho de la cronología, respaldado por una fuente.
public struct ChronologyFact: Identifiable, Equatable, Sendable {
    public var id: String { sourceID }
    public var date: String
    public var summary: String
    public var sourceID: String

    public init(date: String, summary: String, sourceID: String) {
        self.date = date
        self.summary = summary
        self.sourceID = sourceID
    }
}
