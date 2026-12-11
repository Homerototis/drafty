import Foundation

/// Tramo de un párrafo ya interpretado.
public enum Segment: Equatable, Sendable {
    /// Texto tal cual.
    case text(String)
    /// Cita de una fuente conocida, con su número de nota.
    case note(number: Int, sourceID: String)
    /// Token bien formado cuyo ID no está entre las fuentes. Se muestra
    /// marcado y sin enlace.
    case unknown(token: String)
}

/// Nota numerada al pie.
public struct Note: Identifiable, Equatable, Sendable {
    public var id: Int { number }
    public let number: Int
    public let source: Source
}

/// Borrador interpretado: párrafos con sus tramos y las notas en orden.
public struct RenderedDraft: Equatable, Sendable {
    public let paragraphs: [[Segment]]
    public let notes: [Note]
}

public extension Draft {
    /// Numera las notas por orden de primera aparición en el texto. Si un ID
    /// se repite, reutiliza su número. No modifica el borrador.
    func rendered() -> RenderedDraft {
        var numbers: [String: Int] = [:]
        var notes: [Note] = []
        var result: [[Segment]] = []
        for paragraph in paragraphs {
            var segments: [Segment] = []
            for piece in Citation.scan(paragraph) {
                switch piece {
                case .text(let text):
                    segments.append(.text(text))
                case .token(let id):
                    if let number = numbers[id] {
                        segments.append(.note(number: number, sourceID: id))
                    } else if let source = source(id: id) {
                        let number = notes.count + 1
                        numbers[id] = number
                        notes.append(Note(number: number, source: source))
                        segments.append(.note(number: number, sourceID: id))
                    } else {
                        segments.append(.unknown(token: Citation.token(for: id)))
                    }
                }
            }
            result.append(segments)
        }
        return RenderedDraft(paragraphs: result, notes: notes)
    }
}
