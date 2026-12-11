import Foundation

/// Token de cita dentro del borrador: `[[id]]`, donde `id` cumple `[a-z0-9-]+`.
public enum Citation {
    public static func token(for id: String) -> String {
        "[[\(id)]]"
    }

    public static func isValidID(_ id: String) -> Bool {
        !id.isEmpty && id.allSatisfy(isIDCharacter)
    }

    /// Inserta el token de `id` en `selection`, sustituyendo el texto
    /// seleccionado si lo hay. `selection` va en unidades UTF-16, como en
    /// `NSTextView`. Devuelve el texto nuevo y el cursor justo después del
    /// token. Una selección fuera de rango inserta al final.
    public static func insert(id: String, into text: String, selection: NSRange) -> (text: String, selection: NSRange) {
        let source = NSString(string: text)
        let length = source.length
        var location = selection.location
        var selected = selection.length
        if location == NSNotFound || location < 0 || location > length {
            location = length
            selected = 0
        }
        selected = max(0, min(selected, length - location))
        let token = token(for: id)
        let replaced = source.replacingCharacters(in: NSRange(location: location, length: selected), with: token)
        let cursor = NSRange(location: location + token.utf16.count, length: 0)
        return (replaced, cursor)
    }

    enum Piece: Equatable {
        case text(String)
        case token(id: String)
    }

    /// Divide un texto en tramos de texto y tokens bien formados.
    static func scan(_ text: String) -> [Piece] {
        var pieces: [Piece] = []
        var buffer = ""
        var index = text.startIndex
        while index < text.endIndex {
            if text[index...].hasPrefix("[[") {
                let idStart = text.index(index, offsetBy: 2)
                var idEnd = idStart
                while idEnd < text.endIndex, isIDCharacter(text[idEnd]) {
                    idEnd = text.index(after: idEnd)
                }
                if idEnd > idStart, text[idEnd...].hasPrefix("]]") {
                    if !buffer.isEmpty {
                        pieces.append(.text(buffer))
                        buffer = ""
                    }
                    pieces.append(.token(id: String(text[idStart..<idEnd])))
                    index = text.index(idEnd, offsetBy: 2)
                    continue
                }
            }
            buffer.append(text[index])
            index = text.index(after: index)
        }
        if !buffer.isEmpty {
            pieces.append(.text(buffer))
        }
        return pieces
    }

    private static func isIDCharacter(_ character: Character) -> Bool {
        guard let ascii = character.asciiValue else { return false }
        return (97...122).contains(ascii) || (48...57).contains(ascii) || ascii == 45
    }
}
