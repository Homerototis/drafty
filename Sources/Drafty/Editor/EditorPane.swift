import AppKit
import DraftyCore
import SwiftUI

struct EditorPane: View {
    @EnvironmentObject private var store: DraftyStore

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Borrador")
                .font(.headline)
            DraftTextView(store: store)
        }
        .padding()
    }
}

extension Notification.Name {
    static let draftyInsertCitation = Notification.Name("Drafty.Editor.InsertCitation")
}

private struct DraftTextView: NSViewRepresentable {
    @ObservedObject var store: DraftyStore

    func makeCoordinator() -> Coordinator {
        Coordinator(store: store)
    }

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSTextView.scrollableTextView()
        guard let editor = scrollView.documentView as? NSTextView else { return scrollView }

        editor.isRichText = false
        editor.allowsUndo = true
        editor.font = .systemFont(ofSize: NSFont.systemFontSize)
        editor.textContainerInset = NSSize(width: 4, height: 6)
        editor.setAccessibilityLabel("Borrador")
        editor.string = store.text
        editor.delegate = context.coordinator
        context.coordinator.editor = editor
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        context.coordinator.store = store
        guard let editor = context.coordinator.editor, editor.string != store.text else { return }

        let selection = editor.selectedRange()
        editor.string = store.text
        let length = store.text.utf16.count
        let location = min(selection.location, length)
        editor.setSelectedRange(NSRange(location: location, length: min(selection.length, length - location)))
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        var store: DraftyStore
        weak var editor: NSTextView?

        init(store: DraftyStore) {
            self.store = store
            super.init()
            NotificationCenter.default.addObserver(
                self,
                selector: #selector(insertCitation(_:)),
                name: .draftyInsertCitation,
                object: nil
            )
        }

        deinit {
            NotificationCenter.default.removeObserver(self)
        }

        func textDidChange(_ notification: Notification) {
            guard let editor, editor.string != store.text else { return }
            store.text = editor.string
        }

        @objc private func insertCitation(_ notification: Notification) {
            // Cada ventana tiene su propio cursor, aunque comparta el borrador.
            guard notification.object as? DraftyStore === store,
                  let id = notification.userInfo?["sourceID"] as? String,
                  let editor, let window = editor.window, window.isKeyWindow,
                  let textStorage = editor.textStorage else { return }

            let selection = editor.selectedRange()
            let token = Citation.token(for: id)
            guard editor.shouldChangeText(in: selection, replacementString: token) else { return }

            let cursor = store.cite(id, selection: selection)
            textStorage.replaceCharacters(in: selection, with: token)
            editor.didChangeText()
            window.makeFirstResponder(editor)
            editor.setSelectedRange(cursor)
            editor.scrollRangeToVisible(cursor)
        }
    }
}
