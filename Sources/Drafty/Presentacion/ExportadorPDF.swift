import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// Exporta la demanda a PDF. El PDF se genera solo cuando se pide y no se
/// retiene en memoria después de guardarlo, como indica AGENTS.md.
enum ExportadorPDF {
    /// Ancho de la hoja: carta (612 pt). La página del PDF tiene el alto
    /// que necesite el documento; con el caso de la demo es una sola página.
    static let anchoHoja: CGFloat = 612

    /// Muestra el panel de guardado y escribe el PDF. Devuelve `true` si se
    /// guardó, `false` si el usuario canceló. Lanza si no se pudo escribir.
    @MainActor
    static func guardar<Contenido: View>(_ contenido: Contenido) throws -> Bool {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.pdf]
        panel.nameFieldStringValue = "demanda.pdf"
        panel.canCreateDirectories = true
        guard panel.runModal() == .OK, let url = panel.url else {
            return false
        }

        let vista = contenido
            .frame(width: anchoHoja)
            .background(Color.white)
        let renderer = ImageRenderer(content: vista)
        var errorAlEscribir: Error?
        renderer.render { size, dibujar in
            var mediaBox = CGRect(origin: .zero, size: size)
            guard let contexto = CGContext(url as CFURL, mediaBox: &mediaBox, nil) else {
                errorAlEscribir = ErrorExportacion.noSePudoCrear
                return
            }
            contexto.beginPDFPage(nil)
            dibujar(contexto)
            contexto.endPDFPage()
            contexto.closePDF()
        }
        if let errorAlEscribir {
            throw errorAlEscribir
        }
        return true
    }

    enum ErrorExportacion: Error {
        case noSePudoCrear
    }
}
