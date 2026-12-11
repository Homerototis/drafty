import DraftyCore
import SwiftUI

// Versión mínima del esqueleto. El Modelo A la sustituye por el panel
// completo, con el botón «Citar aquí» en cada fragmento.

struct SourcePane: View {
    @EnvironmentObject private var store: DraftyStore

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Fuentes")
                .font(.headline)
            ScrollViewReader { proxy in
                List(store.sources) { source in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(source.title)
                            .font(.subheadline)
                            .bold()
                        Text("Página \(source.page)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(source.excerpt)
                    }
                    .padding(6)
                    .background(store.focusedSourceID == source.id ? Color.accentColor.opacity(0.2) : Color.clear)
                    .id(source.id)
                }
                .onChange(of: store.openRequest) { _, _ in
                    if let id = store.focusedSourceID {
                        withAnimation {
                            proxy.scrollTo(id)
                        }
                    }
                }
            }
        }
        .padding()
    }
}
