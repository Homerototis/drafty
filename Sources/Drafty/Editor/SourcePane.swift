import DraftyCore
import Foundation
import SwiftUI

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
                        Button("Citar aquí") {
                            NotificationCenter.default.post(
                                name: .draftyInsertCitation,
                                object: store,
                                userInfo: ["sourceID": source.id]
                            )
                        }
                        .buttonStyle(.bordered)
                        .accessibilityLabel(Text("Citar aquí: \(source.title)"))
                    }
                    .padding(6)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(store.focusedSourceID == source.id ? Color.accentColor.opacity(0.2) : Color.clear)
                    .accessibilityElement(children: .contain)
                    .accessibilityAddTraits(store.focusedSourceID == source.id ? .isSelected : [])
                    .id(source.id)
                }
                .onChange(of: store.openRequest) { _, _ in
                    if let id = store.focusedSourceID {
                        withAnimation {
                            proxy.scrollTo(id, anchor: .center)
                        }
                    }
                }
            }
        }
        .padding()
    }
}
