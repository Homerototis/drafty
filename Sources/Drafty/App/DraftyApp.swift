import AppKit
import SwiftUI

@main
struct DraftyApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var store = DraftyStore()

    var body: some Scene {
        WindowGroup("Drafty") {
            RootView()
                .environmentObject(store)
                .frame(minWidth: 1000, minHeight: 640)
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    // Con `swift run` no hay paquete de aplicación. Esto hace que la ventana
    // salga al frente, con icono en el Dock y con el teclado.
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}
