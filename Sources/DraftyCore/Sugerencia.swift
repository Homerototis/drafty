import Foundation

/// Petición al endpoint de IA. Las claves JSON son las del contrato.
public struct SuggestionRequest: Codable, Equatable, Sendable {
    public var text: String
    public var sourceIds: [String]
    public var styles: [String]
    public var paragraphCount: Int

    public init(draft: Draft, styles: [String]) {
        self.text = draft.text
        self.sourceIds = draft.sources.map(\.id)
        self.styles = styles
        self.paragraphCount = draft.paragraphs.count
    }
}

/// Respuesta del endpoint de IA.
public struct SuggestionResponse: Codable, Equatable, Sendable {
    public var style: String
    public var chronologyAfterParagraph: Int

    public init(style: String, chronologyAfterParagraph: Int) {
        self.style = style
        self.chronologyAfterParagraph = chronologyAfterParagraph
    }

    /// La presentación llama a esto antes de aplicar una propuesta.
    public func isValid(for request: SuggestionRequest) -> Bool {
        request.styles.contains(style)
            && chronologyAfterParagraph >= 0
            && chronologyAfterParagraph < request.paragraphCount
    }
}
