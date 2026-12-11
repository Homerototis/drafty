import DraftyCore
import Foundation
import SwiftUI

/// Alineación del cuerpo. Por defecto a la izquierda; el justificado
/// completo es la única alternativa, para no abrir decisiones sueltas.
enum AlineacionTexto: String, CaseIterable, Identifiable {
    case izquierda
    case justificado

    var id: String { rawValue }

    var etiqueta: String {
        switch self {
        case .izquierda: return "Izquierda"
        case .justificado: return "Justificado"
        }
    }
}

/// Los cinco estilos de la demanda. Cada uno es un sistema de rejilla
/// (raster): una unidad base y decisiones cerradas de tipografía, espaciado,
/// márgenes y color que salen de esa unidad. El usuario elige el sistema,
/// no cada decisión.
///
/// Los nombres viajan en la petición al endpoint de IA, así que cambiarlos
/// es un cambio de contrato que registra el integrador en AGENTS.md.
enum EstiloDemanda: String, CaseIterable, Identifiable {
    case editorial
    case maximalista
    case clasico
    case arial
    case rejilla2026

    var id: String { rawValue }

    var etiqueta: String {
        switch self {
        case .editorial: return "Editorial"
        case .maximalista: return "Maximalista"
        case .clasico: return "Clásico"
        case .arial: return "Arial"
        case .rejilla2026: return "Rejilla 2026"
        }
    }

    // MARK: Rejilla

    /// Unidad base del raster, en puntos. Todo espaciado es múltiplo suyo.
    var unidad: CGFloat {
        switch self {
        case .editorial, .rejilla2026: return 8
        case .maximalista: return 6
        case .clasico, .arial: return 4
        }
    }

    var margenHoja: CGFloat { unidad * 5 }
    var espacioParrafo: CGFloat { unidad * 2 }
    var espacioSeccion: CGFloat { unidad * 3 }
    var anchoGlosa: CGFloat { unidad * 20 }
    var radioGlosa: CGFloat {
        switch self {
        case .rejilla2026: return 12
        case .maximalista: return 0
        default: return 4
        }
    }

    var grosorRegla: CGFloat {
        switch self {
        case .maximalista: return 6
        case .editorial: return 2
        default: return 1
        }
    }

    /// Las glosas laterales vienen encendidas donde el estilo las prevé
    /// como parte del documento; el usuario puede apagarlas.
    var glosasPorDefecto: Bool {
        switch self {
        case .editorial, .maximalista, .rejilla2026: return true
        case .clasico, .arial: return false
        }
    }

    // MARK: Tipografía

    var fuenteCuerpo: Font {
        switch self {
        case .editorial: return .system(size: 15, design: .serif)
        case .maximalista: return .system(size: 14, weight: .medium)
        case .clasico: return .system(size: 14, design: .serif)
        case .arial: return .custom("Arial", size: 13)
        case .rejilla2026: return .system(size: 14)
        }
    }

    var fuenteTitulo: Font {
        switch self {
        case .editorial: return .system(size: 27, weight: .semibold, design: .serif)
        case .maximalista: return .system(size: 30, weight: .black)
        case .clasico: return .system(size: 17, weight: .semibold, design: .serif)
        case .arial: return .custom("Arial-BoldMT", size: 16)
        case .rejilla2026: return .system(size: 24, weight: .semibold)
        }
    }

    var fuenteEncabezado: Font {
        switch self {
        case .editorial: return .system(size: 12, weight: .semibold, design: .serif)
        case .maximalista: return .system(size: 15, weight: .black)
        case .clasico: return .system(size: 13, weight: .semibold, design: .serif)
        case .arial: return .custom("Arial-BoldMT", size: 13)
        case .rejilla2026: return .system(size: 11, weight: .semibold, design: .monospaced)
        }
    }

    var fuenteNota: Font {
        switch self {
        case .arial: return .custom("Arial", size: 11)
        case .editorial, .clasico: return .system(size: 12, design: .serif)
        default: return .system(size: 12)
        }
    }

    var fuenteGlosa: Font {
        switch self {
        case .arial: return .custom("Arial", size: 10)
        case .editorial, .clasico: return .system(size: 11, design: .serif)
        default: return .system(size: 11)
        }
    }

    var interlineado: CGFloat {
        switch self {
        case .editorial: return 6
        case .maximalista: return 3
        case .clasico: return 5
        case .arial: return 4
        case .rejilla2026: return 5
        }
    }

    var trackingTitulo: CGFloat {
        switch self {
        case .maximalista: return -0.5
        case .rejilla2026: return -0.5
        case .editorial: return 0.5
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

    /// La hoja es un documento: fondo claro y tinta oscura también en modo
    /// oscuro, para que el PDF salga igual que en pantalla.
    var colorFondo: Color {
        switch self {
        case .rejilla2026: return Color(red: 0.98, green: 0.97, blue: 0.94)
        case .editorial: return Color(red: 1.0, green: 0.99, blue: 0.97)
        default: return .white
        }
    }

    var colorAcento: Color {
        switch self {
        case .editorial: return Color(red: 0.45, green: 0.16, blue: 0.12)
        case .maximalista: return Color(red: 0.95, green: 0.35, blue: 0.05)
        case .rejilla2026: return Color(red: 0.05, green: 0.45, blue: 0.50)
        case .clasico, .arial: return .black
        }
    }

    var colorFondoGlosa: Color {
        switch self {
        case .maximalista: return Color(red: 1.0, green: 0.92, blue: 0.82)
        case .rejilla2026: return Color(red: 0.93, green: 0.95, blue: 0.93)
        case .editorial: return Color(red: 0.97, green: 0.94, blue: 0.90)
        default: return Color(red: 0.96, green: 0.96, blue: 0.96)
        }
    }
}

/// La demanda maquetada, sin controles. Es la misma vista en pantalla y en
/// el PDF, salvo el sistema de calor, que es ayuda de redacción y no sale
/// en el documento final.
///
/// Cada párrafo se trata como un hecho. El calor mide cuántas fuentes
/// distintas lo respaldan, con la meta Minto de tres pruebas por hecho:
/// 0 sin prueba, 1 débil, 2 media, 3 o más sólida. Las glosas laterales,
/// al modo de los cuadros de McKinsey o BCG, muestran la fuente citada
/// junto al párrafo que la usa.
struct DemandaDocumento: View {
    let rendered: RenderedDraft
    let sources: [Source]
    let estilo: EstiloDemanda
    let alineacion: AlineacionTexto
    /// Párrafo tras el que va la cronología, o `nil` si no está insertada.
    let cronologiaDespuesDeParrafo: Int?
    let mostrarCalor: Bool
    let mostrarGlosas: Bool
    /// Ancho disponible para decidir si las glosas van al lateral o debajo
    /// del párrafo. En el PDF es el ancho de la hoja.
    let anchoDisponible: CGFloat

    private var glosasLaterales: Bool { anchoDisponible >= 560 }

    var body: some View {
        VStack(alignment: .leading, spacing: estilo.espacioParrafo) {
            encabezado
            Text("Hechos")
                .font(estilo.fuenteEncabezado)
                .textCase(.uppercase)
                .foregroundStyle(estilo.colorAcento)
            argumento
            notas
        }
        .font(estilo.fuenteCuerpo)
        .foregroundStyle(.primary)
        .padding(estilo.margenHoja)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(estilo.colorFondo)
        .environment(\.colorScheme, .light)
    }

    private var encabezado: some View {
        VStack(
            alignment: estilo.alineacionTitulo == .center ? .center : .leading,
            spacing: estilo.unidad
        ) {
            Text("ESCRITO DE DEMANDA")
                .font(estilo.fuenteTitulo)
                .tracking(estilo.trackingTitulo)
                .multilineTextAlignment(estilo.alineacionTextoTitulo)
            Text("Caso ficticio para demostración")
                .font(estilo.fuenteNota)
                .italic()
                .foregroundStyle(.secondary)
                .multilineTextAlignment(estilo.alineacionTextoTitulo)
            Rectangle()
                .fill(estilo.colorAcento)
                .frame(height: estilo.grosorRegla)
                .padding(.top, estilo.unidad)
        }
        .frame(maxWidth: .infinity, alignment: estilo.alineacionTitulo)
        .padding(.bottom, estilo.unidad)
    }

    @ViewBuilder
    private var argumento: some View {
        if rendered.paragraphs.isEmpty {
            Text("El borrador está vacío.")
                .italic()
                .foregroundStyle(.secondary)
        } else {
            ForEach(Array(rendered.paragraphs.enumerated()), id: \.offset) { indice, segmentos in
                filaHecho(segmentos: segmentos)
                if cronologiaDespuesDeParrafo == indice {
                    cronologia
                }
            }
            // Si el borrador se acortó y la cronología quedó fuera de rango,
            // se muestra al final en lugar de desaparecer.
            if let despues = cronologiaDespuesDeParrafo,
               despues >= rendered.paragraphs.count {
                cronologia
            }
        }
    }

    /// Un hecho: indicador de calor, texto y, si el ancho lo permite, sus
    /// glosas al lateral. Si no, las glosas van debajo del párrafo.
    private func filaHecho(segmentos: [Segment]) -> some View {
        let pruebas = pruebasEn(segmentos)
        return HStack(alignment: .top, spacing: estilo.unidad * 1.5) {
            if mostrarCalor {
                indicadorCalor(pruebas: pruebas)
            }
            VStack(alignment: .leading, spacing: estilo.unidad) {
                Text(parrafoAtribuido(segmentos))
                    .lineSpacing(estilo.interlineado)
                    .multilineTextAlignment(.leading)
                    .textSelection(.enabled)
                if mostrarGlosas, !glosasLaterales {
                    glosasDe(segmentos)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if mostrarGlosas, glosasLaterales {
                glosasDe(segmentos)
                    .frame(width: estilo.anchoGlosa, alignment: .leading)
            }
        }
    }

    /// Fuentes distintas que respaldan el hecho. Repetir la misma fuente no
    /// suma: la meta Minto es tres pruebas, no tres citas.
    private func pruebasEn(_ segmentos: [Segment]) -> Int {
        var ids: Set<String> = []
        for segmento in segmentos {
            if case .note(_, let fuenteID) = segmento {
                ids.insert(fuenteID)
            }
        }
        return ids.count
    }

    private func indicadorCalor(pruebas: Int) -> some View {
        VStack(spacing: 2) {
            RoundedRectangle(cornerRadius: 2)
                .fill(colorCalor(pruebas: pruebas))
                .frame(width: 5, height: 28)
            Text("\(min(pruebas, 3))/3")
                .font(.system(size: 9, design: .monospaced))
                .foregroundStyle(.secondary)
        }
        .frame(width: 26)
        .help(textoCalor(pruebas: pruebas))
    }

    private func colorCalor(pruebas: Int) -> Color {
        switch pruebas {
        case 0: return .red
        case 1: return .orange
        case 2: return .yellow
        default: return .green
        }
    }

    private func textoCalor(pruebas: Int) -> String {
        switch pruebas {
        case 0: return "Hecho sin prueba citada"
        case 1: return "Hecho con una prueba; la meta Minto es tres"
        case 2: return "Hecho con dos pruebas; la meta Minto es tres"
        default: return "Hecho con tres o más pruebas"
        }
    }

    /// Cuadros laterales con las fuentes citadas en el párrafo, al modo de
    /// las glosas de McKinsey o BCG: qué es, de dónde sale y en qué página.
    @ViewBuilder
    private func glosasDe(_ segmentos: [Segment]) -> some View {
        let citadas = fuentesCitadasEn(segmentos)
        if !citadas.isEmpty {
            VStack(alignment: .leading, spacing: estilo.unidad) {
                ForEach(citadas) { fuente in
                    VStack(alignment: .leading, spacing: 3) {
                        textoEnlazado(
                            "\(fuente.title), p. \(fuente.page)",
                            fuenteID: fuente.id
                        )
                        .font(estilo.fuenteGlosa.weight(.semibold))
                        Text(fuente.excerpt)
                            .font(estilo.fuenteGlosa)
                            .foregroundStyle(.secondary)
                    }
                    .padding(estilo.unidad + 2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(estilo.colorFondoGlosa)
                    .clipShape(RoundedRectangle(cornerRadius: estilo.radioGlosa))
                    .overlay(
                        RoundedRectangle(cornerRadius: estilo.radioGlosa)
                            .stroke(estilo.colorAcento.opacity(0.35), lineWidth: 1)
                    )
                }
            }
        }
    }

    private func fuentesCitadasEn(_ segmentos: [Segment]) -> [Source] {
        var vistas: Set<String> = []
        var resultado: [Source] = []
        for segmento in segmentos {
            if case .note(_, let fuenteID) = segmento,
               !vistas.contains(fuenteID),
               let fuente = sources.first(where: { $0.id == fuenteID }) {
                vistas.insert(fuenteID)
                resultado.append(fuente)
            }
        }
        return resultado
    }

    private var cronologia: some View {
        VStack(alignment: .leading, spacing: estilo.unidad) {
            Text("Cronología de hechos")
                .font(estilo.fuenteEncabezado)
                .textCase(.uppercase)
                .foregroundStyle(estilo.colorAcento)
            Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 12, verticalSpacing: 6) {
                GridRow {
                    Text("Fecha").fontWeight(.semibold)
                    Text("Hecho").fontWeight(.semibold)
                    Text("Fuente").fontWeight(.semibold)
                }
                Divider()
                    .gridCellColumns(3)
                ForEach(DemoCase.chronology) { hecho in
                    GridRow {
                        Text(hecho.date)
                            .frame(width: 84, alignment: .leading)
                        Text(hecho.summary)
                        fuenteEnlazada(id: hecho.sourceID)
                            .frame(width: 150, alignment: .leading)
                    }
                }
            }
            .font(estilo.fuenteNota)
        }
        .padding(.vertical, estilo.unidad / 2)
    }

    @ViewBuilder
    private var notas: some View {
        if !rendered.notes.isEmpty {
            Divider()
            Text("Notas")
                .font(estilo.fuenteEncabezado)
                .textCase(.uppercase)
                .foregroundStyle(estilo.colorAcento)
            ForEach(rendered.notes) { nota in
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("\(nota.number).")
                        .fontWeight(.semibold)
                    VStack(alignment: .leading, spacing: 2) {
                        textoEnlazado(
                            "\(nota.source.title), p. \(nota.source.page).",
                            fuenteID: nota.source.id
                        )
                        Text("«\(nota.source.excerpt)»")
                            .foregroundStyle(.secondary)
                    }
                }
                .font(estilo.fuenteNota)
            }
        }
    }

    /// Enlace a una fuente por su ID. Si el ID ya no está entre las fuentes,
    /// se muestra marcado y sin enlace, igual que un token desconocido.
    @ViewBuilder
    private func fuenteEnlazada(id: String) -> some View {
        if let fuente = sources.first(where: { $0.id == id }) {
            textoEnlazado("\(fuente.title), p. \(fuente.page)", fuenteID: fuente.id)
        } else {
            Text(id)
                .foregroundStyle(.red)
        }
    }

    /// Texto enlazado a una fuente con la misma URL interna de las
    /// llamadas de nota. Es texto y no botón para que también se dibuje
    /// tal cual en el PDF.
    private func textoEnlazado(_ texto: String, fuenteID: String) -> some View {
        var atribuido = AttributedString(texto)
        atribuido.link = URL(string: "drafty://fuente/\(fuenteID)")
        return Text(atribuido)
            .multilineTextAlignment(.leading)
    }

    /// Un párrafo como un solo texto: la llamada de nota va en superíndice y
    /// enlazada con una URL interna que el panel intercepta para abrir la
    /// fuente. La llamada va pegada a la palabra anterior, como en la web.
    private func parrafoAtribuido(_ segmentos: [Segment]) -> AttributedString {
        var resultado = AttributedString()
        for (indice, segmento) in segmentos.enumerated() {
            switch segmento {
            case .text(let texto):
                var texto = texto
                if indice + 1 < segmentos.count, case .note = segmentos[indice + 1] {
                    while texto.last == " " || texto.last == "\t" || texto.last == "\n" {
                        texto.removeLast()
                    }
                }
                resultado += AttributedString(texto)
            case .note(let numero, let fuenteID):
                var llamada = AttributedString(superindice(numero))
                llamada.link = URL(string: "drafty://fuente/\(fuenteID)")
                resultado += llamada
            case .unknown(let token):
                var marcado = AttributedString(token)
                marcado.foregroundColor = .red
                resultado += marcado
            }
        }
        if alineacion == .justificado {
            // SwiftUI no tiene alineación justificada propia; se pide con
            // el estilo de párrafo. Hay que comprobar en la Mac que el
            // texto lo respeta; si no, toca envolver un NSTextView.
            let estiloParrafo = NSMutableParagraphStyle()
            estiloParrafo.alignment = .justified
            estiloParrafo.lineSpacing = estilo.interlineado
            resultado.paragraphStyle = estiloParrafo
        }
        return resultado
    }

    private func superindice(_ numero: Int) -> String {
        let digitos: [Character: Character] = [
            "0": "⁰", "1": "¹", "2": "²", "3": "³", "4": "⁴",
            "5": "⁵", "6": "⁶", "7": "⁷", "8": "⁸", "9": "⁹",
        ]
        return String(String(numero).map { digitos[$0] ?? $0 })
    }
}
