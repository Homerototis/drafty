import DraftyCore
import Foundation
import SwiftUI

/// Estado compartido entre el editor y la presentación. Es la única copia del
/// borrador en memoria: las vistas leen de aquí y no guardan la suya.
final class DraftyStore: ObservableObject {
    /// Texto del borrador, con sus tokens. Cambia al escribir y al citar.
    @Published var text: String

    /// Fuente abierta por última vez, o `nil` si no hay ninguna.
    @Published private(set) var focusedSourceID: String?

    /// Aumenta en cada `openSource` con éxito, también si se repite la fuente,
    /// para que el panel vuelva a desplazarse hasta ella.
    @Published private(set) var openRequest = 0

    let sources: [Source]

    init(draft: Draft = DemoCase.draft) {
        self.text = draft.text
        self.sources = draft.sources
    }

    /// Foto del borrador para quien lo renderiza.
    var draft: Draft {
        Draft(text: text, sources: sources)
    }

    /// Muestra y enfoca el fragmento citado. Devuelve `false` si el ID no existe.
    @discardableResult
    func openSource(_ id: String) -> Bool {
        guard sources.contains(where: { $0.id == id }) else {
            focusedSourceID = nil
            return false
        }
        focusedSourceID = id
        openRequest += 1
        return true
    }

    /// Inserta la cita de `id` en la selección del editor y devuelve dónde
    /// debe quedar el cursor.
    func cite(_ id: String, selection: NSRange) -> NSRange {
        let result = Citation.insert(id: id, into: text, selection: selection)
        text = result.text
        return result.selection
    }
}
