import SwiftUI

struct RootView: View {
    var body: some View {
        HSplitView {
            EditorPane()
                .frame(minWidth: 320)
            SourcePane()
                .frame(minWidth: 240, idealWidth: 300)
            PresentationPane()
                .frame(minWidth: 360)
        }
    }
}
