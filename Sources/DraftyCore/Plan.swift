import Foundation

/// Plan de maquetación que propone el director editorial (versión 1).
///
/// El plan apunta al texto, no lo copia: una cita destacada es un párrafo y
/// un rango dentro de él, en unidades UTF-16. Quien dibuja lee el texto del
/// borrador. `exhibitTitle` es la única pieza de texto nuevo, y solo se usa
/// si el usuario la acepta de forma expresa.
public struct LayoutPlan: Codable, Equatable, Sendable {
    public struct PullQuote: Codable, Equatable, Sendable {
        public var paragraph: Int
        public var start: Int
        public var end: Int
        public var accentStart: Int?
        public var accentEnd: Int?

        public init(paragraph: Int, start: Int, end: Int, accentStart: Int? = nil, accentEnd: Int? = nil) {
            self.paragraph = paragraph
            self.start = start
            self.end = end
            self.accentStart = accentStart
            self.accentEnd = accentEnd
        }
    }

    public static let formats = ["carta", "oficio", "presentacion"]
    public static let maxExhibitTitleLength = 110
    public static let minPullQuoteLength = 20

    public var version: Int
    public var style: String
    public var format: String
    public var chronologyAfterParagraph: Int
    public var pullQuote: PullQuote?
    public var exhibitTitle: String

    public init(version: Int = 1, style: String, format: String, chronologyAfterParagraph: Int, pullQuote: PullQuote? = nil, exhibitTitle: String = "") {
        self.version = version
        self.style = style
        self.format = format
        self.chronologyAfterParagraph = chronologyAfterParagraph
        self.pullQuote = pullQuote
        self.exhibitTitle = exhibitTitle
    }

    /// Un plan que no pasa esta comprobación se rechaza entero.
    public func isValid(for draft: Draft, styles: [String]) -> Bool {
        let paragraphs = draft.paragraphs
        guard version == 1,
              styles.contains(style),
              LayoutPlan.formats.contains(format),
              chronologyAfterParagraph >= 0,
              chronologyAfterParagraph < paragraphs.count,
              exhibitTitle.count <= LayoutPlan.maxExhibitTitleLength
        else { return false }
        guard let quote = pullQuote else { return true }
        guard quote.paragraph >= 0, quote.paragraph < paragraphs.count else { return false }
        let text = NSString(string: paragraphs[quote.paragraph])
        guard quote.start >= 0,
              quote.end <= text.length,
              quote.end - quote.start >= LayoutPlan.minPullQuoteLength
        else { return false }
        let slice = text.substring(with: NSRange(location: quote.start, length: quote.end - quote.start))
        // Una cita destacada nunca parte ni arrastra un token de cita.
        if slice.contains("[[") || slice.contains("]]") { return false }
        switch (quote.accentStart, quote.accentEnd) {
        case (nil, nil):
            return true
        case let (accentStart?, accentEnd?):
            return accentStart >= quote.start && accentEnd <= quote.end && accentEnd > accentStart
        default:
            return false
        }
    }

    /// Texto literal de la cita destacada, leído del borrador. `nil` si el
    /// plan no trae cita o si ya no es válido para este borrador.
    public func pullQuoteText(in draft: Draft, styles: [String]) -> String? {
        guard let quote = pullQuote, isValid(for: draft, styles: styles) else { return nil }
        let text = NSString(string: draft.paragraphs[quote.paragraph])
        return text.substring(with: NSRange(location: quote.start, length: quote.end - quote.start))
    }
}
