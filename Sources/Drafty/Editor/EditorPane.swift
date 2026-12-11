import SwiftUI

// Versión mínima del esqueleto. El Modelo A la sustituye por el editor
// completo: cursor, «Citar aquí» y foco de vuelta al borrador.

struct EditorPane: View {
    @EnvironmentObject private var store: DraftyStore

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Borrador")
                .font(.headline)
            TextEditor(text: $store.text)
                .font(.body)
        }
        .padding()
    }
}
