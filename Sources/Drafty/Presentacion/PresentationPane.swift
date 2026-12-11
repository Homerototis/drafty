import DraftyCore
import SwiftUI

// Versión mínima del esqueleto. El Modelo B la sustituye por la vista de
// demanda: texto maquetado, notas enlazadas, cronología y PDF.

struct PresentationPane: View {
    @EnvironmentObject private var store: DraftyStore

    var body: some View {
        let rendered = store.draft.rendered()
        VStack(alignment: .leading, spacing: 8) {
            Text("Vista de demanda")
                .font(.headline)
            Text("Pendiente: demanda maquetada, cronología y PDF.")
                .foregroundStyle(.secondary)
            ForEach(rendered.notes) { note in
                Button("\(note.number). \(note.source.title), p. \(note.source.page)") {
                    _ = store.openSource(note.source.id)
                }
                .buttonStyle(.link)
            }
            Spacer()
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
