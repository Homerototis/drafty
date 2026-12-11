import DraftyCore
import Foundation
import SwiftUI

/// Formatos reales de página para pantalla y exportación a PDF.
/// Coinciden con los identificadores de `LayoutPlan.formats` y de la versión web.
enum FormatoPagina: String, CaseIterable, Identifiable {
    case carta
    case oficio
    case presentacion

    var id: String { rawValue }

    var etiqueta: String {
        switch self {
        case .carta: return "Carta"
        case .oficio: return "Oficio"
        case .presentacion: return "Presentación 16:9"
        }
    }

    /// Dimensiones reales en puntos tipográficos (72 pt = 1 pulgada).
    /// Oficio usa la medida mexicana acordada en AGENTS.md (216 × 340 mm ≈ 612 × 964 pt).
    var tamanoPuntos: CGSize {
        switch self {
        case .carta:
            return CGSize(width: 612, height: 792)
        case .oficio:
            return CGSize(width: 612, height: 964)
        case .presentacion:
            return CGSize(width: 960, height: 540)
        }
    }

    var esApaisado: Bool {
        self == .presentacion
    }
}

/// Estilos editoriales de la demanda. Incluye el estilo de la casa (referencia
/// de consultoría), los cinco sistemas de rejilla cerrados y el estilo de
/// lectura accesible (pautas BDA / WCAG 1.4.12).
enum EstiloDemanda: String, CaseIterable, Identifiable {
    case casa
    case editorial
    case maximalista
    case clasico
    case arial
    case rejilla2026
    case accesible

    var id: String { rawValue }

    var etiqueta: String {
        switch self {
        case .casa: return "De la casa"
        case .editorial: return "Editorial"
        case .maximalista: return "Maximalista"
        case .clasico: return "Clásico"
        case .arial: return "Arial"
        case .rejilla2026: return "Rejilla 2026"
        case .accesible: return "Lectura accesible"
        }
    }

    // MARK: Rejilla

    /// Unidad base del raster, en puntos. Todo espaciado es múltiplo suyo.
    var unidad: CGFloat {
        switch self {
        case .casa, .editorial, .rejilla2026: return 8
        case .accesible: return 10
        case .maximalista: return 6
        case .clasico, .arial: return 4
        }
    }

    var margenHoja: CGFloat {
        switch self {
        case .casa: return unidad * 5.5
        case .accesible: return unidad * 4.5
        default: return unidad * 5
        }
    }

    var espacioParrafo: CGFloat {
        switch self {
        case .accesible: return unidad * 2.4
        default: return unidad * 1.75
        }
    }

    var espacioSeccion: CGFloat { unidad * 3 }

    var anchoGlosa: CGFloat {
        switch self {
        case .casa: return 176
        default: return min(max(unidad * 20, 136), 176)
        }
    }

    var radioGlosa: CGFloat {
        switch self {
        case .rejilla2026: return 10
        case .maximalista, .casa: return 0
        default: return 4
        }
    }

    var grosorRegla: CGFloat {
        switch self {
        case .maximalista: return 5
        case .casa: return 3
        case .editorial: return 2
        default: return 1
        }
    }

    var glosasPorDefecto: Bool {
        switch self {
        case .casa, .editorial, .maximalista, .rejilla2026: return true
        case .clasico, .arial, .accesible: return false
        }
    }

    var muestraPortadaEIndice: Bool {
        self == .casa
    }

    var usaMayusculas: Bool {
        self != .accesible
    }

    // MARK: Tipografía

    var fuenteCuerpo: Font {
        switch self {
        case .casa: return .system(size: 13.5, weight: .regular, design: .default)
        case .editorial: return .system(size: 14.5, design: .serif)
        case .maximalista: return .system(size: 13.5, weight: .medium)
        case .clasico: return .system(size: 13.5, design: .serif)
        case .arial: return .custom("Arial", size: 13)
        case .rejilla2026: return .system(size: 13.5)
        case .accesible: return .system(size: 17, weight: .regular, design: .default)
        }
    }

    var fuenteTitulo: Font {
        switch self {
        case .casa: return .system(size: 32, weight: .bold, design: .serif)
        case .editorial: return .system(size: 26, weight: .semibold, design: .serif)
        case .maximalista: return .system(size: 28, weight: .black)
        case .clasico: return .system(size: 18, weight: .semibold, design: .serif)
        case .arial: return .custom("Arial-BoldMT", size: 16)
        case .rejilla2026: return .system(size: 23, weight: .semibold)
        case .accesible: return .system(size: 24, weight: .bold, design: .default)
        }
    }

    var fuenteCitaDestacada: Font {
        switch self {
        case .casa: return .system(size: 22, weight: .bold, design: .serif)
        case .editorial: return .system(size: 19, weight: .semibold, design: .serif)
        case .maximalista: return .system(size: 20, weight: .black)
        case .accesible: return .system(size: 19, weight: .bold)
        default: return .system(size: 17, weight: .semibold, design: .serif)
        }
    }

    var fuenteCifraGrande: Font {
        switch self {
        case .casa: return .system(size: 30, weight: .bold, design: .serif)
        case .maximalista: return .system(size: 30, weight: .black)
        case .accesible: return .system(size: 26, weight: .bold)
        default: return .system(size: 26, weight: .bold, design: .serif)
        }
    }

    var fuenteEncabezado: Font {
        switch self {
        case .casa: return .system(size: 11, weight: .bold, design: .default)
        case .editorial: return .system(size: 12, weight: .semibold, design: .serif)
        case .maximalista: return .system(size: 14, weight: .black)
        case .clasico: return .system(size: 13, weight: .semibold, design: .serif)
        case .arial: return .custom("Arial-BoldMT", size: 13)
        case .rejilla2026: return .system(size: 11, weight: .semibold, design: .monospaced)
        case .accesible: return .system(size: 15, weight: .bold)
        }
    }

    var fuenteNota: Font {
        switch self {
        case .arial: return .custom("Arial", size: 11)
        case .editorial, .clasico: return .system(size: 11.5, design: .serif)
        case .accesible: return .system(size: 14)
        default: return .system(size: 11.5)
        }
    }

    var fuenteGlosa: Font {
        switch self {
        case .arial: return .custom("Arial", size: 10)
        case .editorial, .clasico: return .system(size: 10.5, design: .serif)
        case .accesible: return .system(size: 13)
        default: return .system(size: 10.5)
        }
    }

    var interlineado: CGFloat {
        switch self {
        case .accesible: return 11
        case .editorial, .casa: return 5.5
        case .maximalista: return 3
        case .clasico, .rejilla2026: return 4.5
        case .arial: return 4
        }
    }

    var trackingTitulo: CGFloat {
        switch self {
        case .maximalista, .rejilla2026: return -0.5
        case .editorial: return 0.4
        case .accesible: return 0.6
        default: return 0
        }
    }

    var alineacionTitulo: Alignment {
        switch self {
        case .clasico, .arial: return .center
        default: return .leading
        }
    }

    var alineacionTextoTitulo: TextAlignment {
        switch self {
        case .clasico, .arial: return .center
        default: return .leading
        }
    }

    // MARK: Color

    var colorFondo: Color {
        switch self {
        case .accesible: return Color(red: 0.99, green: 0.975, blue: 0.93)
        case .rejilla2026: return Color(red: 0.98, green: 0.97, blue: 0.94)
        case .editorial: return Color(red: 1.0, green: 0.99, blue: 0.97)
        default: return .white
        }
    }

    var colorAcento: Color {
        switch self {
        case .casa: return Color(red: 0.02, green: 0.22, blue: 0.68)      // azul rey
        case .editorial: return Color(red: 0.45, green: 0.16, blue: 0.12)
        case .maximalista: return Color(red: 0.92, green: 0.32, blue: 0.04)
        case .rejilla2026: return Color(red: 0.05, green: 0.45, blue: 0.50)
        case .accesible: return Color(red: 0.08, green: 0.25, blue: 0.52)
        case .clasico, .arial: return .black
        }
    }

    /// Segundo color para énfasis dentro de citas destacadas y elementos gráficos.
    var colorAcentoSecundario: Color {
        switch self {
        case .casa: return Color(red: 0.04, green: 0.56, blue: 0.88)      // azul claro / turquesa
        case .editorial: return Color(red: 0.72, green: 0.28, blue: 0.18)
        case .maximalista: return Color(red: 0.85, green: 0.12, blue: 0.48)
        case .rejilla2026: return Color(red: 0.02, green: 0.62, blue: 0.65)
        case .accesible: return Color(red: 0.08, green: 0.25, blue: 0.52)
        case .clasico, .arial: return Color(red: 0.22, green: 0.22, blue: 0.22)
        }
    }

    var colorMagentaEditorial: Color {
        Color(red: 0.86, green: 0.31, blue: 0.62)
    }

    var colorTurquesaEditorial: Color {
        Color(red: 0.05, green: 0.74, blue: 0.76)
    }

    var colorFondoGlosa: Color {
        switch self {
        case .casa: return Color(red: 0.94, green: 0.96, blue: 1.0)
        case .maximalista: return Color(red: 1.0, green: 0.92, blue: 0.82)
        case .rejilla2026: return Color(red: 0.93, green: 0.95, blue: 0.93)
        case .editorial: return Color(red: 0.97, green: 0.94, blue: 0.90)
        case .accesible: return Color(red: 0.95, green: 0.93, blue: 0.87)
        default: return Color(red: 0.96, green: 0.96, blue: 0.96)
        }
    }
}

// MARK: - Plan del Director Editorial y Cifras Verificadas

/// Rango literal de una cifra o plazo dentro del texto de una fuente.
/// El texto nunca viaja copiado en el plan aplicado: se lee de `Source.excerpt`.
struct RangoCifraFuente: Codable, Equatable, Sendable {
    var document: String
    var start: Int
    var end: Int
    var contextStart: Int
    var contextEnd: Int
}

/// Cifra verificada lista para dibujarse desde la fuente original.
struct CifraResuelta: Equatable, Identifiable {
    var id: String { "\(sourceID)-\(cifra)-\(contexto)" }
    let sourceID: String
    let sourceTitle: String
    let sourcePage: Int
    let cifra: String
    let contexto: String
}

/// Cita destacada activa sobre el borrador. Guarda el texto original solo para
/// detectar si el párrafo cambió y retirarse automáticamente, como manda el contrato.
struct CitaDestacadaActiva: Equatable {
    let pullQuote: LayoutPlan.PullQuote
    let textoEsperado: String

    func resolver(en parrafos: [String]) -> (prefijo: String, acento: String?, sufijo: String)? {
        guard pullQuote.paragraph >= 0, pullQuote.paragraph < parrafos.count else {
            return nil
        }
        let ns = NSString(string: parrafos[pullQuote.paragraph])
        guard pullQuote.start >= 0,
              pullQuote.end <= ns.length,
              pullQuote.end > pullQuote.start
        else {
            return nil
        }
        let actual = ns.substring(with: NSRange(location: pullQuote.start, length: pullQuote.end - pullQuote.start))
        guard actual == textoEsperado else {
            return nil
        }
        if let aStart = pullQuote.accentStart,
           let aEnd = pullQuote.accentEnd,
           aStart >= pullQuote.start,
           aEnd <= pullQuote.end,
           aEnd > aStart {
            let pre = ns.substring(with: NSRange(location: pullQuote.start, length: aStart - pullQuote.start))
            let acc = ns.substring(with: NSRange(location: aStart, length: aEnd - aStart))
            let suf = ns.substring(with: NSRange(location: aEnd, length: pullQuote.end - aEnd))
            return (pre, acc, suf)
        }
        return (actual, nil, "")
    }
}

/// Petición enviada a `POST /plan` (compatible también con `POST /sugerir`).
struct PeticionPlanEditorial: Codable {
    struct DocumentoFuente: Codable {
        var id: String
        var title: String
        var text: String
    }

    var text: String
    var sourceIds: [String]
    var styles: [String]
    var paragraphCount: Int
    var paragraphs: [String]
    var formats: [String]
    var documents: [DocumentoFuente]

    init(draft: Draft, styles: [String], formats: [String]) {
        let parrafos = draft.paragraphs
        self.text = draft.text
        self.sourceIds = draft.sources.map(\.id)
        self.styles = styles
        self.paragraphCount = parrafos.count
        self.paragraphs = parrafos
        self.formats = formats
        self.documents = draft.sources.map {
            DocumentoFuente(id: $0.id, title: $0.title, text: $0.excerpt)
        }
    }
}

/// Rango literal de una barra comparativa de cantidades dentro de un párrafo del borrador.
struct RangoBarraCantidad: Codable, Equatable, Sendable {
    var paragraph: Int
    var amountStart: Int
    var amountEnd: Int
    var labelStart: Int
    var labelEnd: Int
}

struct GraficaPlanRecibida: Codable, Equatable, Sendable {
    var type: String
    var bars: [RangoBarraCantidad]
}

struct BarraCantidadResuelta: Equatable, Identifiable {
    var id: String { "\(rotulo)-\(cantidadLiteral)" }
    let rotulo: String
    let cantidadLiteral: String
    let valorNumerico: Double
}

struct GraficaBarrasActiva: Equatable {
    struct BarraEsperada: Equatable {
        let rango: RangoBarraCantidad
        let cantidadEsperada: String
        let rotuloEsperado: String
    }

    let barras: [BarraEsperada]

    static func parsearMonto(_ texto: String) -> Double? {
        let patron = #"(\d{1,3}(?:[, ]\d{3})+|\d+)(?:\.(\d+))?"#
        guard let regex = try? NSRegularExpression(pattern: patron),
              let match = regex.firstMatch(in: texto, range: NSRange(texto.startIndex..., in: texto)),
              let rEntero = Range(match.range(at: 1), in: texto)
        else { return nil }
        var limpio = texto[rEntero].replacingOccurrences(of: ",", with: "").replacingOccurrences(of: " ", with: "")
        if match.range(at: 2).location != NSNotFound, let rDec = Range(match.range(at: 2), in: texto) {
            limpio += "." + texto[rDec]
        }
        guard var valor = Double(limpio) else { return nil }
        let lower = texto.lowercased()
        if lower.contains("millón") || lower.contains("millon") {
            valor *= 1_000_000
        } else if lower.range(of: #"\bmil\b"#, options: .regularExpression) != nil {
            valor *= 1_000
        }
        return valor.isFinite && valor > 0 ? valor : nil
    }

    func resolver(en parrafos: [String]) -> [BarraCantidadResuelta]? {
        var resueltas: [BarraCantidadResuelta] = []
        for item in barras {
            let r = item.rango
            guard r.paragraph >= 0, r.paragraph < parrafos.count else { return nil }
            let ns = NSString(string: parrafos[r.paragraph])
            guard r.amountStart >= 0, r.amountEnd <= ns.length, r.amountEnd > r.amountStart,
                  r.labelStart >= 0, r.labelEnd <= ns.length, r.labelEnd > r.labelStart
            else { return nil }
            let cant = ns.substring(with: NSRange(location: r.amountStart, length: r.amountEnd - r.amountStart))
            let rot = ns.substring(with: NSRange(location: r.labelStart, length: r.labelEnd - r.labelStart))
            guard cant == item.cantidadEsperada,
                  rot == item.rotuloEsperado,
                  let valor = Self.parsearMonto(cant)
            else { return nil }
            resueltas.append(BarraCantidadResuelta(rotulo: rot, cantidadLiteral: cant, valorNumerico: valor))
        }
        return resueltas.count >= 2 ? resueltas : nil
    }
}

/// Respuesta de `POST /plan`, que envuelve `LayoutPlan` v1 de `DraftyCore` más `stats` y `chart`.
struct RespuestaPlanEditorial: Codable, Equatable {
    var version: Int
    var style: String
    var format: String
    var chronologyAfterParagraph: Int
    var pullQuote: LayoutPlan.PullQuote?
    var stats: [RangoCifraFuente]?
    var chart: GraficaPlanRecibida?
    var exhibitTitle: String

    var layoutPlan: LayoutPlan {
        LayoutPlan(
            version: version,
            style: style,
            format: format,
            chronologyAfterParagraph: chronologyAfterParagraph,
            pullQuote: pullQuote,
            exhibitTitle: exhibitTitle
        )
    }

    func construirGraficaActiva(en parrafos: [String]) -> GraficaBarrasActiva? {
        guard let chart, chart.type == "bars" else { return nil }
        var esperadas: [GraficaBarrasActiva.BarraEsperada] = []
        for b in chart.bars.prefix(4) {
            guard b.paragraph >= 0, b.paragraph < parrafos.count else { continue }
            let ns = NSString(string: parrafos[b.paragraph])
            guard b.amountStart >= 0, b.amountEnd <= ns.length, b.amountEnd > b.amountStart,
                  b.amountEnd - b.amountStart <= 40,
                  b.labelStart >= 0, b.labelEnd <= ns.length, b.labelEnd > b.labelStart,
                  b.labelEnd - b.labelStart <= 70
            else { continue }
            let cant = ns.substring(with: NSRange(location: b.amountStart, length: b.amountEnd - b.amountStart))
            let rot = ns.substring(with: NSRange(location: b.labelStart, length: b.labelEnd - b.labelStart))
            guard !rot.contains("[["), !rot.contains("]]"),
                  GraficaBarrasActiva.parsearMonto(cant) != nil
            else { continue }
            esperadas.append(.init(rango: b, cantidadEsperada: cant, rotuloEsperado: rot))
        }
        let activa = GraficaBarrasActiva(barras: esperadas)
        return activa.resolver(en: parrafos) != nil ? activa : nil
    }

    /// Extrae únicamente las cifras cuyos rangos UTF-16 existen literalmente en `sources`.
    func cifrasVerificadas(en sources: [Source]) -> [CifraResuelta] {
        guard let stats else { return [] }
        var resultado: [CifraResuelta] = []
        for item in stats.prefix(3) {
            guard let fuente = sources.first(where: { $0.id == item.document }) else { continue }
            let ns = NSString(string: fuente.excerpt)
            guard item.contextStart >= 0,
                  item.contextEnd <= ns.length,
                  item.contextEnd > item.contextStart,
                  item.start >= item.contextStart,
                  item.end <= item.contextEnd,
                  item.end > item.start
            else { continue }
            let cifra = ns.substring(with: NSRange(location: item.start, length: item.end - item.start))
                .trimmingCharacters(in: .whitespacesAndNewlines)
            let contexto = ns.substring(with: NSRange(location: item.contextStart, length: item.contextEnd - item.contextStart))
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard !cifra.isEmpty, cifra.count <= 28, !contexto.isEmpty else { continue }
            resultado.append(
                CifraResuelta(
                    sourceID: fuente.id,
                    sourceTitle: fuente.title,
                    sourcePage: fuente.page,
                    cifra: cifra,
                    contexto: contexto
                )
            )
        }
        return resultado
    }
}
