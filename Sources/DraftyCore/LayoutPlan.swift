import Foundation

public enum EditorialFormat: String, Codable, Sendable {
    case carta, oficio, presentacion

    public var width: Int { self == .presentacion ? 960 : 612 }
    public var height: Int {
        switch self {
        case .carta: return 792
        case .oficio: return 1008
        case .presentacion: return 540
        }
    }
}

public struct EditorialQuote: Codable, Sendable {
    public let paragraph: Int
    public let range: EditorialRange
    /// Optional range relative to the extracted quote.
    public let accent: EditorialRange?
}

public struct EditorialFigure: Codable, Sendable {
    public let sourceID: String
    public let range: EditorialRange
}

public struct EditorialPage: Codable, Sendable {
    public enum Kind: String, Codable, Sendable { case cover, narrative, timeline, sources }
    public let kind: Kind
    public let paragraphs: [Int]?
    public let quote: EditorialQuote?
    public let figures: [EditorialFigure]?
}

public struct LayoutPlan: Codable, Sendable {
    public let version: Int
    public let format: EditorialFormat
    public let pages: [EditorialPage]

    public enum Invalid: Error { case version, page, reference, coverage }

    public static func standard(for project: DraftProject, format: EditorialFormat) -> Self {
        let paragraphs = Array(project.draft.paragraphs.indices)
        var pages = [EditorialPage(kind: .cover, paragraphs: nil, quote: nil, figures: nil)]
        if !paragraphs.isEmpty {
            pages.append(EditorialPage(kind: .narrative, paragraphs: paragraphs, quote: nil, figures: nil))
        }
        if project.documents.contains(where: { $0.date != nil && $0.fact != nil }) {
            pages.append(EditorialPage(kind: .timeline, paragraphs: nil, quote: nil, figures: nil))
        }
        if !project.draft.sources.isEmpty {
            pages.append(EditorialPage(kind: .sources, paragraphs: nil, quote: nil, figures: nil))
        }
        return Self(version: 1, format: format, pages: pages)
    }

    public func resolve(for project: DraftProject) throws -> EditorialComposition {
        try project.validate()
        guard version == 1 else { throw Invalid.version }
        let draft = project.draft
        let rendered = draft.rendered()
        let blocks = draft.blocks
        let paragraphCount = blocks.count
        guard !pages.isEmpty, pages.count <= paragraphCount + 3 else { throw Invalid.page }
        let chronology = project.documents.compactMap { doc -> EditorialComposition.Event? in
            guard let date = doc.date, let fact = doc.fact else { return nil }
            return .init(date: date, fact: fact, title: doc.title)
        }
        var nextParagraph = 0
        var singleton = Set<EditorialPage.Kind>()
        let compositions = try pages.enumerated().map { index, page -> EditorialComposition.Page in
            if page.kind != .narrative {
                guard singleton.insert(page.kind).inserted, page.paragraphs == nil, page.quote == nil,
                      page.figures == nil else { throw Invalid.page }
                switch page.kind {
                case .cover: guard index == 0 else { throw Invalid.page }
                case .timeline: guard !chronology.isEmpty else { throw Invalid.page }
                case .sources: guard index == pages.count - 1, !draft.sources.isEmpty else { throw Invalid.page }
                case .narrative: break
                }
                return .init(kind: page.kind, blocks: [], quote: nil, figures: [])
            }
            guard let indexes = page.paragraphs, !indexes.isEmpty,
                  (page.figures?.count ?? 0) <= 4 else { throw Invalid.page }
            let pageBlocks = try indexes.map { paragraph -> EditorialComposition.Block in
                guard paragraph == nextParagraph, blocks.indices.contains(paragraph) else { throw Invalid.coverage }
                nextParagraph += 1
                return EditorialComposition.Block(kind: blocks[paragraph].kind, segments: rendered.paragraphs[paragraph].map {
                    switch $0 {
                    case .text(let value), .unknown(let value):
                        return .init(text: value, note: nil)
                    case .note(let number, _):
                        return .init(text: nil, note: number)
                    }
                })
            }
            let quote = try page.quote.map { quote -> EditorialComposition.Quote in
                guard indexes.contains(quote.paragraph),
                      let text = quote.range.text(in: blocks[quote.paragraph].text),
                      !text.contains("[["), !text.contains("]]") else { throw Invalid.reference }
                guard let accent = quote.accent else { return .init(before: text, accent: nil, after: "") }
                let value = text as NSString
                guard let emphasized = accent.text(in: text) else { throw Invalid.reference }
                return .init(before: value.substring(to: accent.start), accent: emphasized, after: value.substring(from: accent.end))
            }
            let figures = try (page.figures ?? []).map { figure -> EditorialComposition.Figure in
                guard let source = draft.source(id: figure.sourceID),
                      let value = figure.range.text(in: source.excerpt),
                      value.range(of: #"^[+−-]?\s*\p{Sc}?\s*\d[\d.,\u00a0 ]*%?$"#, options: .regularExpression) != nil else { throw Invalid.reference }
                let note = rendered.notes.first(where: { $0.source.id == source.id })?.number
                return .init(value: value, title: source.title, page: source.page, note: note)
            }
            return .init(kind: .narrative, blocks: pageBlocks, quote: quote, figures: figures)
        }
        guard nextParagraph == paragraphCount, rendered.notes.isEmpty || singleton.contains(.sources) else { throw Invalid.coverage }
        let notes = rendered.notes.map { note in
            let source = note.source
            return EditorialComposition.Reference(number: note.number, id: source.id, title: source.title, page: source.page, excerpt: source.excerpt)
        }
        return EditorialComposition(title: project.title, width: format.width, height: format.height, pages: compositions, notes: notes, chronology: chronology)
    }
}

public struct EditorialComposition: Encodable, Sendable {
    public struct Run: Encodable, Sendable { public let text: String?; public let note: Int? }
    public struct Block: Encodable, Sendable { public let kind: DraftBlockKind; public let segments: [Run] }
    public struct Quote: Encodable, Sendable { public let before: String; public let accent: String?; public let after: String }
    public struct Figure: Encodable, Sendable { public let value: String; public let title: String; public let page: Int; public let note: Int? }
    public struct Event: Encodable, Sendable { public let date: String; public let fact: String; public let title: String }
    public struct Reference: Encodable, Sendable {
        public let number: Int
        public let id: String
        public let title: String
        public let page: Int
        public let excerpt: String
    }
    public struct Page: Encodable, Sendable {
        public let kind: EditorialPage.Kind
        public let blocks: [Block]
        public let quote: Quote?
        public let figures: [Figure]
    }
    public let title: String
    public let width: Int
    public let height: Int
    public let pages: [Page]
    public let notes: [Reference]
    public let chronology: [Event]
}
