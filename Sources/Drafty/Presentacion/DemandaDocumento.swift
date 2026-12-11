import DraftyCore
import SwiftUI

/// Estilos de la demanda. Son los únicos estilos a medida de la app; todo lo
/// demás usa el sistema de diseño de SwiftUI. Los nombres coinciden con los
/// de la versión web porque viajan en la petición al endpoint de IA.
enum EstiloDemanda: String, CaseIterable, Identifiable {
    case clasico
    case moderno

    var id: String { rawValue }

    var etiqueta: String {
        switch self {
        case .clasico: return "Clásico"
        case .moderno: return "Moderno"
        }
    }

    /// Tipografía del cuerpo: serif del sistema en clásico, la del sistema
    /// en moderno. Sin fuentes propias.
    var fuenteCuerpo: Font {
        switch self {
        case .clasico: return .system(.body, design: .serif)
        case .moderno: return .body
        }
    }

    var fuenteTitulo: Font {
        switch self {
        case .clasico: return .system(.title3, design: .serif).weight(.semibold)
        case .moderno: return .title3.weight(.semibold)
        }
    }

    var alineacionTitulo: Alignment {
        switch self {
        case .clasico: return .center
        case .moderno: return .leading
        }
    }

    var alineacionTextoTitulo: TextAlignment {
        switch self {
        case .clasico: return .center
        case .moderno: return .leading
        }
    }
}

/// La demanda maquetada, sin controles. Es la misma vista en pantalla y en el
/// PDF: argumento, cronología si está insertada y notas con título y página.
///
/// Como la hoja de la versión web, es un documento: fondo blanco y tinta
/// oscura también en modo oscuro, para que el PDF salga igual que en pantalla.
struct DemandaDocumento: View {
    let rendered: RenderedDraft
    let sources: [Source]
    let estilo: EstiloDemanda
    /// Párrafo tras el que va la cronología, o `nil` si no está insertada.
    let cronologiaDespuesDeParrafo: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            encabezado
            Text("Hechos")
                .font(.headline)
                .textCase(.uppercase)
            argumento
            notas
        }
        .font(estilo.fuenteCuerpo)
        .foregroundStyle(.primary)
        .padding(32)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white)
        .environment(\.colorScheme, .light)
    }

    private var encabezado: some View {
        VStack(alignment: estilo.alineacionTitulo == .center ? .center : .leading, spacing: 4) {
            Text("ESCRITO DE DEMANDA")
                .font(estilo.fuenteTitulo)
                .multilineTextAlignment(estilo.alineacionTextoTitulo)
            Text("Caso ficticio para demostración")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(estilo.alineacionTextoTitulo)
        }
        .frame(maxWidth: .infinity, alignment: estilo.alineacionTitulo)
        .padding(.bottom, 8)
    }

    @ViewBuilder
    private var argumento: some View {
        if rendered.paragraphs.isEmpty {
            Text("El borrador está vacío.")
                .italic()
                .foregroundStyle(.secondary)
        } else {
            ForEach(Array(rendered.paragraphs.enumerated()), id: \.offset) { indice, segmentos in
                Text(parrafoAtribuido(segmentos))
                    .lineSpacing(estilo == .clasico ? 5 : 4)
                    .textSelection(.enabled)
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

    private var cronologia: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Cronología de hechos")
                .font(.headline)
                .textCase(.uppercase)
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
            .font(.callout)
        }
        .padding(.vertical, 4)
    }

    @ViewBuilder
    private var notas: some View {
        if !rendered.notes.isEmpty {
            Divider()
            Text("Notas")
                .font(.headline)
                .textCase(.uppercase)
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
                .font(.callout)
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
