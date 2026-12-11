import DraftyCore
import Foundation
import SwiftUI

/// Unidad atómica de composición para paginar sin cortar párrafos ni cuadros.
enum BloqueEditorial: Identifiable {
    case portadaCasa(seccionesIndice: [String])
    case encabezadoGeneral
    case rotuloSeccion(String)
    case cifrasFuentes([CifraResuelta])
    case graficaBarras(numeroCuadro: Int, barras: [BarraCantidadResuelta])
    case parrafo(indice: Int, segmentos: [Segment], crudo: String)
    case citaDestacada(indice: Int, prefijo: String, acento: String?, sufijo: String)
    case cronologia
    case notas([Note])

    var id: String {
        switch self {
        case .portadaCasa: return "portada-casa"
        case .encabezadoGeneral: return "encabezado-general"
        case .rotuloSeccion(let s): return "seccion-\(s)"
        case .cifrasFuentes: return "cifras-fuentes"
        case .graficaBarras(let n, _): return "grafica-barras-\(n)"
        case .parrafo(let i, _, _): return "parrafo-\(i)"
        case .citaDestacada(let i, _, _, _): return "cita-\(i)"
        case .cronologia: return "cronologia"
        case .notas: return "notas"
        }
    }
}

/// Página compuesta por el paginador determinista.
struct PaginaEditorial: Identifiable {
    let numero: Int
    let bloquesIzquierda: [BloqueEditorial]
    /// En formato `presentacion` (16:9), permite situar cuadros, citas de impacto
    /// o cifras en la mitad derecha de la lámina al estilo de consultoría.
    let bloquesDerecha: [BloqueEditorial]
    let esPortadaApaisada: Bool

    var id: Int { numero }
}

/// Compone la lista de páginas de la demanda según el formato (Carta, Oficio o 16:9).
enum PaginadorEditorial {
    static let tituloDocumento = "Escrito de demanda"
    static let subtituloDocumento = "Caso ficticio para demostración"

    static func paginar(
        rendered: RenderedDraft,
        parrafosCrudos: [String],
        estilo: EstiloDemanda,
        formato: FormatoPagina,
        cronologiaDespuesDeParrafo: Int?,
        citaActiva: CitaDestacadaActiva?,
        cifras: [CifraResuelta],
        graficaActiva: GraficaBarrasActiva? = nil
    ) -> [PaginaEditorial] {
        let barrasResueltas = graficaActiva?.resolver(en: parrafosCrudos)
        let seccionesIndice = construirIndice(
            parrafosCrudos: parrafosCrudos,
            incluyeCronologia: cronologiaDespuesDeParrafo != nil,
            incluyeNotas: !rendered.notes.isEmpty
        )

        var secuencia: [BloqueEditorial] = []
        if estilo.muestraPortadaEIndice {
            secuencia.append(.portadaCasa(seccionesIndice: seccionesIndice))
        } else {
            secuencia.append(.encabezadoGeneral)
        }

        if !cifras.isEmpty {
            secuencia.append(.cifrasFuentes(cifras))
        }

        secuencia.append(.rotuloSeccion("Hechos"))

        if rendered.paragraphs.isEmpty {
            secuencia.append(.parrafo(indice: 0, segmentos: [.text("El borrador está vacío.")], crudo: ""))
        } else {
            var cronologiaColocada = false
            for (indice, segmentos) in rendered.paragraphs.enumerated() {
                let crudo = indice < parrafosCrudos.count ? parrafosCrudos[indice] : ""
                secuencia.append(.parrafo(indice: indice, segmentos: segmentos, crudo: crudo))

                if let citaActiva,
                   citaActiva.pullQuote.paragraph == indice,
                   let resuelta = citaActiva.resolver(en: parrafosCrudos) {
                    secuencia.append(
                        .citaDestacada(
                            indice: indice,
                            prefijo: resuelta.prefijo,
                            acento: resuelta.acento,
                            sufijo: resuelta.sufijo
                        )
                    )
                }

                if cronologiaDespuesDeParrafo == indice {
                    secuencia.append(.cronologia)
                    cronologiaColocada = true
                }
            }
            if cronologiaDespuesDeParrafo != nil, !cronologiaColocada {
                secuencia.append(.cronologia)
            }
        }

        if let barrasResueltas {
            let numero = cronologiaDespuesDeParrafo != nil ? 2 : 1
            secuencia.append(.graficaBarras(numeroCuadro: numero, barras: barrasResueltas))
        }

        if !rendered.notes.isEmpty {
            secuencia.append(.notas(rendered.notes))
        }

        if formato.esApaisado {
            return paginarPresentacion16x9(secuencia: secuencia, estilo: estilo)
        } else {
            return paginarVertical(secuencia: secuencia, estilo: estilo, formato: formato)
        }
    }

    private static func construirIndice(
        parrafosCrudos: [String],
        incluyeCronologia: Bool,
        incluyeNotas: Bool
    ) -> [String] {
        var entradas: [String] = ["1. Hechos"]
        for crudo in parrafosCrudos {
            let limpio = crudo.trimmingCharacters(in: .whitespacesAndNewlines)
            if limpio.hasPrefix("#") {
                let titulo = limpio.drop(while: { $0 == "#" || $0 == " " })
                if !titulo.isEmpty {
                    entradas.append("• \(titulo)")
                }
            }
        }
        if incluyeCronologia {
            entradas.append("2. Cuadro 1 · Cronología")
        }
        if incluyeNotas {
            entradas.append("\(incluyeCronologia ? "3" : "2"). Fuentes y notas")
        }
        return entradas
    }

    private static func paginarVertical(
        secuencia: [BloqueEditorial],
        estilo: EstiloDemanda,
        formato: FormatoPagina
    ) -> [PaginaEditorial] {
        let altoDisponible = formato.tamanoPuntos.height - (estilo.margenHoja * 2) - 34
        var paginas: [PaginaEditorial] = []
        var actual: [BloqueEditorial] = []
        var acumulado: CGFloat = 0

        for bloque in secuencia {
            let alto = estimarAltoVertical(bloque, estilo: estilo)
            if !actual.isEmpty && (acumulado + alto > altoDisponible) {
                paginas.append(
                    PaginaEditorial(
                        numero: paginas.count + 1,
                        bloquesIzquierda: actual,
                        bloquesDerecha: [],
                        esPortadaApaisada: false
                    )
                )
                actual = [bloque]
                acumulado = alto
            } else {
                actual.append(bloque)
                acumulado += alto + estilo.espacioParrafo
            }
        }

        if !actual.isEmpty {
            paginas.append(
                PaginaEditorial(
                    numero: paginas.count + 1,
                    bloquesIzquierda: actual,
                    bloquesDerecha: [],
                    esPortadaApaisada: false
                )
            )
        }

        return paginas
    }

    /// En Presentación 16:9 refluye los bloques en láminas apaisadas:
    /// portada 50/50 dedicada en estilo `casa`, y pliegos de dos mitades cuando
    /// hay cuadros, citas destacadas o cifras verificadas.
    private static func paginarPresentacion16x9(
        secuencia: [BloqueEditorial],
        estilo: EstiloDemanda
    ) -> [PaginaEditorial] {
        let altoDisponible: CGFloat = 540 - (estilo.margenHoja * 2) - 32
        var paginas: [PaginaEditorial] = []
        var izq: [BloqueEditorial] = []
        var der: [BloqueEditorial] = []
        var altoIzq: CGFloat = 0
        var altoDer: CGFloat = 0

        func cerrarLamina() {
            guard !izq.isEmpty || !der.isEmpty else { return }
            paginas.append(
                PaginaEditorial(
                    numero: paginas.count + 1,
                    bloquesIzquierda: izq,
                    bloquesDerecha: der,
                    esPortadaApaisada: false
                )
            )
            izq = []
            der = []
            altoIzq = 0
            altoDer = 0
        }

        for bloque in secuencia {
            switch bloque {
            case .portadaCasa:
                cerrarLamina()
                paginas.append(
                    PaginaEditorial(
                        numero: paginas.count + 1,
                        bloquesIzquierda: [bloque],
                        bloquesDerecha: [],
                        esPortadaApaisada: true
                    )
                )
            case .cronologia, .citaDestacada, .cifrasFuentes, .graficaBarras:
                let h = estimarAltoApaisado(bloque, estilo: estilo)
                if altoDer + h <= altoDisponible {
                    der.append(bloque)
                    altoDer += h + estilo.espacioParrafo
                } else {
                    cerrarLamina()
                    der.append(bloque)
                    altoDer = h
                }
            default:
                let h = estimarAltoApaisado(bloque, estilo: estilo)
                if !izq.isEmpty && (altoIzq + h > altoDisponible) {
                    cerrarLamina()
                }
                izq.append(bloque)
                altoIzq += h + estilo.espacioParrafo
            }
        }
        cerrarLamina()
        return paginas
    }

    private static func estimarAltoVertical(_ bloque: BloqueEditorial, estilo: EstiloDemanda) -> CGFloat {
        switch bloque {
        case .portadaCasa(let secciones):
            return 215 + CGFloat(secciones.count * 18)
        case .encabezadoGeneral:
            return 88
        case .rotuloSeccion:
            return 28
        case .cifrasFuentes:
            return 104
        case .graficaBarras(_, let barras):
            return 84 + CGFloat(barras.count) * 34
        case .citaDestacada(_, let pre, let acc, let suf):
            let total = pre.count + (acc?.count ?? 0) + suf.count
            let lineas = max(CGFloat(total) / 38.0, 2)
            return lineas * 28 + 36
        case .parrafo(_, _, let crudo):
            let chars = max(crudo.count, 60)
            let factor = estilo == .accesible ? 42.0 : 54.0
            let lineas = ceil(CGFloat(chars) / factor)
            let altoLinea: CGFloat = estilo == .accesible ? 29 : 21
            return max(lineas * altoLinea + 18, 58)
        case .cronologia:
            return 230
        case .notas(let notas):
            return 44 + CGFloat(notas.count) * 48
        }
    }

    private static func estimarAltoApaisado(_ bloque: BloqueEditorial, estilo: EstiloDemanda) -> CGFloat {
        switch bloque {
        case .portadaCasa:
            return 440
        case .encabezadoGeneral:
            return 74
        case .rotuloSeccion:
            return 24
        case .cifrasFuentes:
            return 110
        case .graficaBarras(_, let barras):
            return 84 + CGFloat(barras.count) * 34
        case .citaDestacada(_, let pre, let acc, let suf):
            let total = pre.count + (acc?.count ?? 0) + suf.count
            let lineas = ceil(CGFloat(total) / 32.0)
            return max(lineas * 27 + 34, 96)
        case .parrafo(_, _, let crudo):
            let chars = max(crudo.count, 50)
            let lineas = ceil(CGFloat(chars) / 48.0)
            return max(lineas * 21 + 16, 54)
        case .cronologia:
            return 250
        case .notas(let notas):
            return 38 + CGFloat(notas.count) * 42
        }
    }
}

/// Dibuja una página individual de la demanda con la proporción exacta de su
/// `FormatoPagina`. Se reutiliza idéntica en pantalla y en `ExportadorPDF`.
struct PaginaDemandaView: View {
    let pagina: PaginaEditorial
    let totalPaginas: Int
    let sources: [Source]
    let estilo: EstiloDemanda
    let formato: FormatoPagina
    let tituloCuadro: String
    let mostrarCalor: Bool
    let mostrarGlosas: Bool
    let mostrarRejilla: Bool

    private var tamano: CGSize { formato.tamanoPuntos }

    private var glosasAlMargen: Bool {
        !formato.esApaisado && estilo != .accesible
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            estilo.colorFondo
            if mostrarRejilla {
                FondoRejillaView(paso: estilo.unidad, color: estilo.colorAcento)
            }
            VStack(alignment: .leading, spacing: 0) {
                if pagina.esPortadaApaisada,
                   let primero = pagina.bloquesIzquierda.first,
                   case .portadaCasa(let secciones) = primero {
                    portadaApaisada50x50(secciones: secciones)
                } else if formato.esApaisado && !pagina.bloquesDerecha.isEmpty {
                    pliegoApaisadoDosMitades
                } else {
                    columnaBloques(pagina.bloquesIzquierda, permiteGlosaLateral: glosasAlMargen)
                }
                Spacer(minLength: estilo.unidad)
                pieDePagina
            }
            .padding(estilo.margenHoja)
        }
        .font(estilo.fuenteCuerpo)
        .foregroundStyle(.primary)
        .frame(width: tamano.width, height: tamano.height, alignment: .topLeading)
        .clipped()
        .environment(\.colorScheme, .light)
    }

    // MARK: - Portada 50/50 (Presentación 16:9, estilo de la casa)

    private func portadaApaisada50x50(secciones: [String]) -> some View {
        HStack(alignment: .top, spacing: estilo.unidad * 3.5) {
            IlustracionGeometricaView(estilo: estilo)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            VStack(alignment: .leading, spacing: estilo.unidad * 1.5) {
                Text("DRAFTY · INFORME JURÍDICO")
                    .font(estilo.fuenteEncabezado)
                    .tracking(1.2)
                    .foregroundStyle(estilo.colorAcento)
                Spacer(minLength: 4)
                tituloCasaBicolor
                Text(PaginadorEditorial.subtituloDocumento)
                    .font(estilo.fuenteNota)
                    .foregroundStyle(.secondary)
                Divider()
                indiceEditorial(secciones: secciones)
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var pliegoApaisadoDosMitades: some View {
        HStack(alignment: .top, spacing: estilo.unidad * 3) {
            columnaBloques(pagina.bloquesIzquierda, permiteGlosaLateral: false)
                .frame(maxWidth: .infinity, alignment: .topLeading)
            Rectangle()
                .fill(estilo.colorAcento.opacity(0.18))
                .frame(width: 1)
            columnaBloques(pagina.bloquesDerecha, permiteGlosaLateral: false)
                .frame(maxWidth: .infinity, alignment: .topLeading)
        }
    }

    private func columnaBloques(_ bloques: [BloqueEditorial], permiteGlosaLateral: Bool) -> some View {
        VStack(alignment: .leading, spacing: estilo.espacioParrafo) {
            ForEach(bloques) { bloque in
                vistaBloque(bloque, permiteGlosaLateral: permiteGlosaLateral)
            }
        }
    }

    @ViewBuilder
    private func vistaBloque(_ bloque: BloqueEditorial, permiteGlosaLateral: Bool) -> some View {
        switch bloque {
        case .portadaCasa(let secciones):
            portadaVerticalCasa(secciones: secciones)
        case .encabezadoGeneral:
            encabezadoGeneral
        case .rotuloSeccion(let titulo):
            Text(estilo.usaMayusculas ? titulo.uppercased() : titulo)
                .font(estilo.fuenteEncabezado)
                .tracking(estilo.usaMayusculas ? 0.8 : 0)
                .foregroundStyle(estilo.colorAcento)
        case .cifrasFuentes(let cifras):
            bloqueCifrasVerificadas(cifras)
        case .graficaBarras(let numero, let barras):
            GraficaBarrasEditorialView(barras: barras, numeroCuadro: numero, estilo: estilo)
        case .parrafo(_, let segmentos, let crudo):
            filaParrafo(segmentos: segmentos, crudo: crudo, permiteGlosaLateral: permiteGlosaLateral)
        case .citaDestacada(_, let pre, let acc, let suf):
            bloqueCitaDestacada(prefijo: pre, acento: acc, sufijo: suf)
        case .cronologia:
            cuadroCronologia
        case .notas(let lista):
            bloqueNotas(lista)
        }
    }

    // MARK: - Bloques individuales

    private func portadaVerticalCasa(secciones: [String]) -> some View {
        VStack(alignment: .leading, spacing: estilo.unidad * 1.5) {
            IlustracionGeometricaView(estilo: estilo)
                .frame(height: 112)
            HStack(alignment: .top, spacing: estilo.unidad * 3) {
                VStack(alignment: .leading, spacing: 6) {
                    tituloCasaBicolor
                    Text(PaginadorEditorial.subtituloDocumento)
                        .font(estilo.fuenteNota)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                indiceEditorial(secciones: secciones)
                    .frame(width: estilo.anchoGlosa)
            }
            Rectangle()
                .fill(estilo.colorAcento)
                .frame(height: estilo.grosorRegla)
        }
    }

    private var tituloCasaBicolor: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Escrito de")
                .font(estilo.fuenteTitulo)
                .foregroundStyle(estilo.colorAcento)
            Text("demanda")
                .font(estilo.fuenteTitulo)
                .foregroundStyle(.primary)
        }
    }

    private func indiceEditorial(secciones: [String]) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(estilo.usaMayusculas ? "CONTENIDO" : "Contenido")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(estilo.colorAcento)
            ForEach(Array(secciones.enumerated()), id: \.offset) { idx, entrada in
                VStack(alignment: .leading, spacing: 3) {
                    Text(entrada)
                        .font(estilo.fuenteGlosa.weight(.medium))
                        .foregroundStyle(.primary)
                    Rectangle()
                        .fill(idx % 2 == 0 ? estilo.colorAcento.opacity(0.35) : estilo.colorTurquesaEditorial.opacity(0.55))
                        .frame(height: 1.5)
                }
            }
        }
    }

    private var encabezadoGeneral: some View {
        VStack(
            alignment: estilo.alineacionTitulo == .center ? .center : .leading,
            spacing: estilo.unidad
        ) {
            Text(estilo.usaMayusculas ? "ESCRITO DE DEMANDA" : "Escrito de demanda")
                .font(estilo.fuenteTitulo)
                .tracking(estilo.trackingTitulo)
                .multilineTextAlignment(estilo.alineacionTextoTitulo)
            Text(PaginadorEditorial.subtituloDocumento)
                .font(estilo.fuenteNota)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(estilo.alineacionTextoTitulo)
            Rectangle()
                .fill(estilo.colorAcento)
                .frame(height: estilo.grosorRegla)
                .padding(.top, estilo.unidad * 0.5)
        }
        .frame(maxWidth: .infinity, alignment: estilo.alineacionTitulo)
    }

    private func bloqueCifrasVerificadas(_ cifras: [CifraResuelta]) -> some View {
        HStack(alignment: .top, spacing: estilo.unidad * 2) {
            ForEach(cifras) { item in
                VStack(alignment: .leading, spacing: 4) {
                    Rectangle()
                        .fill(estilo.colorAcento)
                        .frame(height: 2.5)
                    Text(item.cifra)
                        .font(estilo.fuenteCifraGrande)
                        .foregroundStyle(estilo.colorAcento)
                    Text("«\(item.contexto)»")
                        .font(estilo.fuenteGlosa)
                        .foregroundStyle(.secondary)
                        .lineLimit(3)
                    textoEnlazado("\(item.sourceTitle), p. \(item.sourcePage)", fuenteID: item.sourceID)
                        .font(estilo.fuenteGlosa.weight(.semibold))
                }
                .frame(maxWidth: .infinity, alignment: .topLeading)
            }
        }
        .padding(.vertical, 4)
    }

    private func bloqueCitaDestacada(prefijo: String, acento: String?, sufijo: String) -> some View {
        var compuesto = AttributedString("«\(prefijo)")
        if let acento, !acento.isEmpty {
            var resaltado = AttributedString(acento)
            if estilo == .accesible {
                resaltado.underlineStyle = .single
            } else {
                resaltado.foregroundColor = estilo.colorAcentoSecundario
            }
            compuesto += resaltado
        }
        compuesto += AttributedString("\(sufijo)»")

        return HStack(alignment: .top, spacing: estilo.unidad * 1.5) {
            Rectangle()
                .fill(estilo.colorAcento)
                .frame(width: 4)
            Text(compuesto)
                .font(estilo.fuenteCitaDestacada)
                .foregroundStyle(estilo == .casa ? estilo.colorAcento : .primary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, estilo.unidad * 0.75)
        .padding(.horizontal, estilo.unidad)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(estilo.colorFondoGlosa.opacity(0.65))
        .clipShape(RoundedRectangle(cornerRadius: estilo.radioGlosa))
    }

    // MARK: - Párrafos, Markdown ligero, cajas y glosas

    @ViewBuilder
    private func filaParrafo(
        segmentos: [Segment],
        crudo: String,
        permiteGlosaLateral: Bool
    ) -> some View {
        let limpio = crudo.trimmingCharacters(in: .whitespacesAndNewlines)
        if limpio.hasPrefix("![") && limpio.hasSuffix("]") {
            let pie = String(limpio.dropFirst(2).dropLast())
            marcoImagenReservada(pie: pie)
        } else if limpio.contains("|"), limpio.hasPrefix("!") {
            cifrasManualesView(crudo: limpio)
        } else {
            let esCaja = limpio.hasPrefix("> ")
            let pruebas = pruebasEn(segmentos)

            HStack(alignment: .top, spacing: estilo.unidad * 1.5) {
                if mostrarCalor {
                    indicadorCalor(pruebas: pruebas)
                }
                VStack(alignment: .leading, spacing: estilo.unidad * 0.75) {
                    cuerpoParrafo(segmentos: segmentos, esCaja: esCaja, crudoLimpio: limpio)
                    if mostrarGlosas, !permiteGlosaLateral {
                        glosasDe(segmentos)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                if mostrarGlosas, permiteGlosaLateral {
                    glosasDe(segmentos)
                        .frame(width: estilo.anchoGlosa, alignment: .leading)
                }
            }
        }
    }

    @ViewBuilder
    private func cuerpoParrafo(segmentos: [Segment], esCaja: Bool, crudoLimpio: String) -> some View {
        if crudoLimpio.hasPrefix("#") {
            let nivel = crudoLimpio.prefix(while: { $0 == "#" }).count
            Text(parrafoAtribuido(segmentos, quitarPrefijoMarkdown: true))
                .font(nivel == 1 ? estilo.fuenteCitaDestacada : estilo.fuenteEncabezado)
                .foregroundStyle(estilo.colorAcento)
                .fixedSize(horizontal: false, vertical: true)
        } else if esCaja {
            HStack(alignment: .top, spacing: estilo.unidad) {
                Rectangle()
                    .fill(estilo.colorAcento)
                    .frame(width: 3)
                Text(parrafoAtribuido(segmentos, quitarPrefijoCaja: true))
                    .lineSpacing(estilo.interlineado)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(estilo.unidad * 1.25)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(estilo.colorFondoGlosa)
            .clipShape(RoundedRectangle(cornerRadius: estilo.radioGlosa))
        } else {
            Text(parrafoAtribuido(segmentos))
                .lineSpacing(estilo.interlineado)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func marcoImagenReservada(pie: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            ZStack {
                RoundedRectangle(cornerRadius: estilo.radioGlosa)
                    .fill(estilo.colorFondoGlosa)
                    .frame(height: 84)
                RoundedRectangle(cornerRadius: estilo.radioGlosa)
                    .strokeBorder(style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
                    .foregroundStyle(estilo.colorAcento.opacity(0.5))
                    .frame(height: 84)
                Text("Espacio reservado · \(pie)")
                    .font(estilo.fuenteGlosa)
                    .foregroundStyle(.secondary)
            }
            Text(pie)
                .font(estilo.fuenteGlosa)
                .foregroundStyle(.secondary)
        }
    }

    private func cifrasManualesView(crudo: String) -> some View {
        let filas = crudo
            .split(separator: "\n")
            .compactMap { linea -> (String, String)? in
                let t = linea.trimmingCharacters(in: .whitespaces)
                guard t.hasPrefix("!") else { return nil }
                let partes = t.dropFirst().split(separator: "|", maxSplits: 1).map {
                    $0.trimmingCharacters(in: .whitespaces)
                }
                guard partes.count == 2 else { return nil }
                return (partes[0], partes[1])
            }
        return HStack(alignment: .top, spacing: estilo.unidad * 2) {
            ForEach(Array(filas.enumerated()), id: \.offset) { _, par in
                VStack(alignment: .leading, spacing: 4) {
                    Rectangle().fill(estilo.colorAcento).frame(height: 2)
                    Text(par.0)
                        .font(estilo.fuenteCifraGrande)
                        .foregroundStyle(estilo.colorAcento)
                    Text(par.1)
                        .font(estilo.fuenteGlosa)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    // MARK: - Calor Minto y glosas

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
                .frame(width: 5, height: 24)
            Text("\(min(pruebas, 3))/3")
                .font(.system(size: 8.5, design: .monospaced))
                .foregroundStyle(.secondary)
        }
        .frame(width: 24)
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

    @ViewBuilder
    private func glosasDe(_ segmentos: [Segment]) -> some View {
        let citadas = fuentesCitadasEn(segmentos)
        if !citadas.isEmpty {
            VStack(alignment: .leading, spacing: estilo.unidad * 0.75) {
                ForEach(citadas, id: \.fuente.id) { item in
                    VStack(alignment: .leading, spacing: 2) {
                        textoEnlazado(
                            "\(item.numero). \(item.fuente.title), p. \(item.fuente.page)",
                            fuenteID: item.fuente.id
                        )
                        .font(estilo.fuenteGlosa.weight(.semibold))
                        Text(item.fuente.excerpt)
                            .font(estilo.fuenteGlosa)
                            .foregroundStyle(.secondary)
                            .lineLimit(3)
                    }
                    .padding(estilo.unidad)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(estilo.colorFondoGlosa)
                    .clipShape(RoundedRectangle(cornerRadius: estilo.radioGlosa))
                    .overlay(
                        RoundedRectangle(cornerRadius: estilo.radioGlosa)
                            .stroke(estilo.colorAcento.opacity(0.28), lineWidth: 1)
                    )
                }
            }
        }
    }

    private func fuentesCitadasEn(_ segmentos: [Segment]) -> [(numero: Int, fuente: Source)] {
        var vistas: Set<String> = []
        var resultado: [(Int, Source)] = []
        for segmento in segmentos {
            if case .note(let numero, let fuenteID) = segmento,
               !vistas.contains(fuenteID),
               let fuente = sources.first(where: { $0.id == fuenteID }) {
                vistas.insert(fuenteID)
                resultado.append((numero, fuente))
            }
        }
        return resultado
    }

    // MARK: - Cuadro 1 (Línea de tiempo + tabla con filetes horizontales)

    private var cuadroCronologia: some View {
        VStack(alignment: .leading, spacing: estilo.unidad * 0.75) {
            HStack(spacing: 8) {
                if estilo == .casa {
                    Text("CUADRO 1")
                        .font(.system(size: 9.5, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2.5)
                        .background(Capsule().fill(estilo.colorAcento))
                } else {
                    Text(estilo.usaMayusculas ? "CUADRO 1" : "Cuadro 1")
                        .font(estilo.fuenteGlosa.weight(.bold))
                        .foregroundStyle(estilo.colorAcento)
                }
                Spacer()
            }

            Text(tituloCuadro.isEmpty ? "Cronología de hechos" : tituloCuadro)
                .font(estilo.fuenteEncabezado)
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)

            LineaTiempoVectorialView(
                hechos: DemoCase.chronology,
                sources: sources,
                estilo: estilo
            )

            Rectangle().fill(estilo.colorAcento.opacity(0.5)).frame(height: 1)
            ForEach(DemoCase.chronology) { hecho in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(hecho.date)
                        .fontWeight(.semibold)
                        .frame(width: 78, alignment: .leading)
                    Text(hecho.summary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    fuenteEnlazada(id: hecho.sourceID)
                        .frame(width: 142, alignment: .leading)
                }
                .font(estilo.fuenteGlosa)
                .padding(.vertical, 2)
                Rectangle().fill(Color.secondary.opacity(0.2)).frame(height: 0.75)
            }
            Text("Fuente: expediente documental citado en el escrito.")
                .font(.system(size: 9.5))
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, estilo.unidad * 0.5)
    }

    // MARK: - Notas y Pie de página

    private func bloqueNotas(_ lista: [Note]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Rectangle().fill(estilo.colorAcento.opacity(0.35)).frame(height: 1)
            Text(estilo.usaMayusculas ? "FUENTES CITADAS" : "Fuentes citadas")
                .font(estilo.fuenteEncabezado)
                .foregroundStyle(estilo.colorAcento)
            ForEach(lista) { nota in
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("\(nota.number).")
                        .fontWeight(.semibold)
                    VStack(alignment: .leading, spacing: 1.5) {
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

    private var pieDePagina: some View {
        VStack(spacing: 4) {
            Rectangle()
                .fill(Color.secondary.opacity(0.25))
                .frame(height: 0.75)
            HStack {
                Text("Drafty · \(PaginadorEditorial.tituloDocumento)")
                Spacer()
                Text("\(pagina.numero) / \(totalPaginas)")
                    .monospacedDigit()
            }
            .font(.system(size: 9.5))
            .foregroundStyle(.secondary)
        }
    }

    // MARK: - Construcción de texto atribuido y enlaces

    @ViewBuilder
    private func fuenteEnlazada(id: String) -> some View {
        if let fuente = sources.first(where: { $0.id == id }) {
            textoEnlazado("\(fuente.title), p. \(fuente.page)", fuenteID: fuente.id)
        } else {
            Text(id).foregroundStyle(.red)
        }
    }

    private func textoEnlazado(_ texto: String, fuenteID: String) -> some View {
        var atribuido = AttributedString(texto)
        atribuido.link = URL(string: "drafty://fuente/\(fuenteID)")
        return Text(atribuido)
            .multilineTextAlignment(.leading)
    }

    private func parrafoAtribuido(
        _ segmentos: [Segment],
        quitarPrefijoCaja: Bool = false,
        quitarPrefijoMarkdown: Bool = false
    ) -> AttributedString {
        var resultado = AttributedString()
        for (indice, segmento) in segmentos.enumerated() {
            switch segmento {
            case .text(let original):
                var texto = original
                if indice == 0 {
                    if quitarPrefijoCaja, texto.hasPrefix("> ") {
                        texto = String(texto.dropFirst(2))
                    } else if quitarPrefijoMarkdown {
                        texto = String(texto.drop(while: { $0 == "#" || $0 == " " }))
                    }
                }
                if indice + 1 < segmentos.count, case .note = segmentos[indice + 1] {
                    while texto.last == " " || texto.last == "\t" || texto.last == "\n" {
                        texto.removeLast()
                    }
                }
                if indice == 0, !quitarPrefijoMarkdown {
                    resultado += destacarEntradaJuridica(en: texto)
                } else {
                    resultado += AttributedString(texto)
                }
            case .note(let numero, let fuenteID):
                let textoLlamada = estilo == .accesible ? " [\(numero)]" : superindice(numero)
                var llamada = AttributedString(textoLlamada)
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

    /// Destaca rótulos iniciales como «PRIMERO.», «SEGUNDO.», «TERCERO.» o «ÚNICO.».
    private func destacarEntradaJuridica(en texto: String) -> AttributedString {
        let prefijos = ["PRIMERO.", "SEGUNDO.", "TERCERO.", "CUARTO.", "QUINTO.", "ÚNICO."]
        for prefijo in prefijos where texto.hasPrefix(prefijo) {
            var rotulo = AttributedString(prefijo)
            rotulo.foregroundColor = estilo.colorAcento
            rotulo.inlinePresentationIntent = .stronglyEmphasized
            let resto = AttributedString(String(texto.dropFirst(prefijo.count)))
            return rotulo + resto
        }
        return AttributedString(texto)
    }

    private func superindice(_ numero: Int) -> String {
        let digitos: [Character: Character] = [
            "0": "⁰", "1": "¹", "2": "²", "3": "³", "4": "⁴",
            "5": "⁵", "6": "⁶", "7": "⁷", "8": "⁸", "9": "⁹",
        ]
        return String(String(numero).map { digitos[$0] ?? $0 })
    }
}
