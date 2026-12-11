import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// Exporta la demanda a un PDF multipágina real con la medida exacta del
/// formato elegido (Carta, Oficio mexicano o Presentación 16:9).
/// El PDF se genera bajo demanda y no se conserva en memoria tras escribirlo.
enum ExportadorPDF {
    @MainActor
    static func guardar(paginas: [PaginaDemandaView], formato: FormatoPagina) throws -> Bool {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.pdf]
        panel.nameFieldStringValue = "demanda-\(formato.rawValue).pdf"
        panel.canCreateDirectories = true
        guard panel.runModal() == .OK, let url = panel.url else {
            return false
        }
        try escribir(paginas: paginas, formato: formato, en: url)
        return true
    }

    @MainActor
    static func escribir(
        paginas: [PaginaDemandaView],
        formato: FormatoPagina,
        en url: URL
    ) throws {
        let tamanoHoja = formato.tamanoPuntos
        var mediaBox = CGRect(origin: .zero, size: tamanoHoja)
        guard let contexto = CGContext(url as CFURL, mediaBox: &mediaBox, nil) else {
            throw ErrorExportacion.noSePudoCrear
        }

        for vistaPagina in paginas {
            let renderer = ImageRenderer(content: vistaPagina)
            contexto.beginPDFPage(nil)
            renderer.render { _, dibujar in
                dibujar(contexto)
            }
            contexto.endPDFPage()
        }

        contexto.closePDF()
    }

    enum ErrorExportacion: Error {
        case noSePudoCrear
    }
}
