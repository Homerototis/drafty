import DraftyCore
import SwiftUI

/// Propuesta lista para revisión del abogado (puede venir de `POST /plan` o de `POST /sugerir`).
private struct PropuestaEnRevision: Equatable {
    var style: String
    var format: String?
    var chronologyAfterParagraph: Int
    var plan: RespuestaPlanEditorial?
    var textoCitaLeido: String?
    var cifrasVerificadas: [CifraResuelta]
    var graficaPropuesta: GraficaBarrasActiva?
}

/// Vista de demanda (Modelo B): paginación multipágina real en Carta, Oficio y
/// Presentación 16:9, estilos de rejilla + estilo de la casa y accesible,
/// director editorial (`LayoutPlan` v1 con rangos literales, cifras de fuentes
/// y aprobación expresa de texto nuevo), calor Minto, glosas, línea de tiempo
/// vectorial y exportación a PDF.
///
/// No escribe en `store.text`: todo el estado editorial vive en esta vista.
struct PresentationPane: View {
    @EnvironmentObject private var store: DraftyStore

    @State private var estilo: EstiloDemanda = .casa
    @State private var formato: FormatoPagina = .carta
    @State private var cronologiaDespuesDeParrafo: Int?
    @State private var mostrarCalor = true
    @State private var mostrarGlosas = true
    @State private var mostrarRejilla = false

    @State private var maquetado: RenderedDraft?
    @State private var parrafosMaquetados: [String] = []
    @State private var textoMaquetado = ""

    @State private var citaActiva: CitaDestacadaActiva?
    @State private var cifrasActivas: [CifraResuelta] = []
    @State private var graficaActiva: GraficaBarrasActiva?
    @State private var tituloCuadro = ""

    @State private var propuesta: PropuestaEnRevision?
    @State private var aceptarTituloPropuesto = false
    @State private var consultando = false
    @State private var mensaje: String?
    @State private var mensajeEsError = false

    /// Dirección base del servidor de IA (vive en una sola constante, como pide AGENTS.md).
    private static let servidorBase = URL(string: "http://localhost:8787")!

    private var hayCambiosSinMaquetar: Bool {
        maquetado != nil && store.text != textoMaquetado
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            controles
            if hayCambiosSinMaquetar {
                bandaCambios
            }
            if let propuesta {
                bandaPropuesta(propuesta)
            }
            if let mensaje {
                Text(mensaje)
                    .font(.footnote)
                    .foregroundStyle(mensajeEsError ? Color.red : Color.secondary)
                    .padding(.horizontal, 12)
                    .padding(.bottom, 8)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            Divider()
            visorPaginas
                .background(Color(nsColor: .underPageBackgroundColor))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onAppear {
            if maquetado == nil {
                maquetar()
            }
        }
        .onChange(of: estilo) { _, nuevo in
            mostrarGlosas = nuevo.glosasPorDefecto
        }
        .environment(\.openURL, OpenURLAction { url in
            guard url.scheme == "drafty", url.host == "fuente" else {
                return .systemAction
            }
            _ = store.openSource(url.lastPathComponent)
            return .handled
        })
    }

    // MARK: - Visor de hojas paginadas

    private var visorPaginas: some View {
        GeometryReader { geometria in
            ScrollView {
                if let maquetado {
                    let vistas = construirVistasPaginas(rendered: maquetado, paraPDF: false)
                    let tamanoHoja = formato.tamanoPuntos
                    let anchoUtil = max(geometria.size.width - 32, 260)
                    let escala = min(1.0, anchoUtil / tamanoHoja.width)

                    VStack(spacing: 20) {
                        ForEach(Array(vistas.enumerated()), id: \.offset) { _, vistaPagina in
                            vistaPagina
                                .shadow(color: .black.opacity(0.14), radius: 8, x: 0, y: 3)
                                .scaleEffect(escala, anchor: .top)
                                .frame(
                                    width: tamanoHoja.width * escala,
                                    height: tamanoHoja.height * escala,
                                    alignment: .top
                                )
                        }
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity)
                }
            }
        }
    }

    private func construirVistasPaginas(rendered: RenderedDraft, paraPDF: Bool) -> [PaginaDemandaView] {
        let paginas = PaginadorEditorial.paginar(
            rendered: rendered,
            parrafosCrudos: parrafosMaquetados,
            estilo: estilo,
            formato: formato,
            cronologiaDespuesDeParrafo: cronologiaDespuesDeParrafo,
            citaActiva: citaActiva,
            cifras: cifrasActivas,
            graficaActiva: graficaActiva
        )
        let total = max(paginas.count, 1)
        return paginas.map { pagina in
            PaginaDemandaView(
                pagina: pagina,
                totalPaginas: total,
                sources: store.sources,
                estilo: estilo,
                formato: formato,
                tituloCuadro: tituloCuadro,
                mostrarCalor: mostrarCalor && !paraPDF,
                mostrarGlosas: mostrarGlosas,
                mostrarRejilla: mostrarRejilla && !paraPDF
            )
        }
    }

    /// Corre la maquetación: toma la foto actual del borrador y retira la cita
    /// destacada si su párrafo cambió, como exige el contrato de `LayoutPlan`.
    private func maquetar() {
        let draft = store.draft
        let parrafos = draft.paragraphs
        maquetado = draft.rendered()
        parrafosMaquetados = parrafos
        textoMaquetado = store.text

        if let cita = citaActiva, cita.resolver(en: parrafos) == nil {
            citaActiva = nil
        }
        if let grafica = graficaActiva, grafica.resolver(en: parrafos) == nil {
            graficaActiva = nil
        }
    }

    // MARK: - Controles

    private var controles: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text("Vista de demanda")
                    .font(.headline)
                Spacer()
                Button("Maquetar") {
                    maquetar()
                    avisar("Documento maquetado en \(formato.etiqueta).")
                }
                .buttonStyle(.borderedProminent)
                Button("Guardar como PDF") {
                    exportarPDF()
                }
            }

            HStack(spacing: 8) {
                Picker("Estilo", selection: $estilo) {
                    ForEach(EstiloDemanda.allCases) { item in
                        Text(item.etiqueta).tag(item)
                    }
                }
                .fixedSize()

                Picker("Formato", selection: $formato) {
                    ForEach(FormatoPagina.allCases) { item in
                        Text(item.etiqueta).tag(item)
                    }
                }
                .fixedSize()

                Spacer()
            }

            HStack(spacing: 12) {
                Toggle("Calor de hechos", isOn: $mostrarCalor)
                Toggle("Glosas", isOn: $mostrarGlosas)
                Toggle("Rejilla", isOn: $mostrarRejilla)
                Spacer()
            }
            .toggleStyle(.switch)
            .controlSize(.small)

            if mostrarCalor {
                leyendaCalor
            }

            HStack(spacing: 8) {
                Button(cronologiaDespuesDeParrafo == nil ? "Insertar cronología" : "Quitar cronología") {
                    alternarCronologia()
                }
                if cronologiaDespuesDeParrafo != nil,
                   let cantidad = maquetado?.paragraphs.count, cantidad > 0 {
                    Picker("Después del párrafo", selection: selectorCronologia) {
                        ForEach(0..<cantidad, id: \.self) { indice in
                            Text("\(indice + 1)").tag(indice)
                        }
                    }
                    .fixedSize()
                }
                Button {
                    sugerirInfografia()
                } label: {
                    if consultando {
                        ProgressView()
                            .controlSize(.small)
                    }
                    Text("Sugerir infografía")
                }
                .disabled(consultando)
                Spacer()
            }
        }
        .padding(12)
    }

    private var leyendaCalor: some View {
        HStack(spacing: 10) {
            Text("Pruebas por hecho (meta Minto: 3)")
                .font(.caption)
                .foregroundStyle(.secondary)
            ForEach(
                Array([(Color.red, "0"), (Color.orange, "1"), (Color.yellow, "2"), (Color.green, "3+")].enumerated()),
                id: \.offset
            ) { _, nivel in
                HStack(spacing: 3) {
                    Circle()
                        .fill(nivel.0)
                        .frame(width: 8, height: 8)
                    Text(nivel.1)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
        }
    }

    private var bandaCambios: some View {
        HStack(spacing: 8) {
            Text("Hay cambios en el borrador sin maquetar.")
                .font(.callout)
            Spacer()
            Button("Maquetar ahora") {
                maquetar()
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(12)
        .background(Color.orange.opacity(0.15))
    }

    private var selectorCronologia: Binding<Int> {
        Binding(
            get: { cronologiaDespuesDeParrafo ?? 0 },
            set: { cronologiaDespuesDeParrafo = $0 }
        )
    }

    private func alternarCronologia() {
        if cronologiaDespuesDeParrafo == nil {
            cronologiaDespuesDeParrafo = max((maquetado?.paragraphs.count ?? 1) - 1, 0)
            avisar("Cronología insertada.")
        } else {
            cronologiaDespuesDeParrafo = nil
            tituloCuadro = ""
            avisar("Cronología retirada.")
        }
    }

    // MARK: - Revisión del plan del Director Editorial

    private func bandaPropuesta(_ propuesta: PropuestaEnRevision) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            let nombreEstilo = EstiloDemanda(rawValue: propuesta.style)?.etiqueta ?? propuesta.style
            let detalleFormato = propuesta.format.flatMap { FormatoPagina(rawValue: $0)?.etiqueta }.map { ", formato \($0)" } ?? ""

            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Propuesta editorial: estilo \(nombreEstilo)\(detalleFormato), con el Cuadro 1 después del párrafo \(propuesta.chronologyAfterParagraph + 1).")
                        .font(.callout.weight(.medium))

                    if let cita = propuesta.textoCitaLeido,
                       let pq = propuesta.plan?.pullQuote {
                        Text("Cita destacada (párrafo \(pq.paragraph + 1)): «\(cita)»")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    if !propuesta.cifrasVerificadas.isEmpty {
                        let lista = propuesta.cifrasVerificadas.map(\.cifra).joined(separator: " · ")
                        Text("Cifras verificadas en fuentes: \(lista)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    if let g = propuesta.graficaPropuesta {
                        Text("Gráfica comparativa de barras (\(g.barras.count) cantidades literales del borrador).")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
                Button("Aplicar") {
                    aplicar(propuesta)
                }
                .buttonStyle(.borderedProminent)
                Button("Descartar") {
                    self.propuesta = nil
                    avisar("Propuesta descartada.")
                }
            }

            if let plan = propuesta.plan, !plan.exhibitTitle.isEmpty {
                Toggle(isOn: $aceptarTituloPropuesto) {
                    Text("Usar el título que propone el agente para el cuadro: «\(plan.exhibitTitle)». Es texto nuevo, no del borrador.")
                        .font(.caption)
                }
                .toggleStyle(.checkbox)
            }
        }
        .padding(12)
        .background(Color.accentColor.opacity(0.12))
    }

    // MARK: - PDF

    private func exportarPDF() {
        if maquetado == nil {
            maquetar()
        }
        guard let rendered = maquetado else { return }
        do {
            let vistas = construirVistasPaginas(rendered: rendered, paraPDF: true)
            if try ExportadorPDF.guardar(paginas: vistas, formato: formato) {
                avisar("PDF guardado (\(vistas.count) pág. en \(formato.etiqueta)).")
            }
        } catch {
            avisar("No se pudo guardar el PDF.", esError: true)
        }
    }

    // MARK: - Consulta al Director Editorial (`POST /plan` con fallback a `POST /sugerir`)

    private func sugerirInfografia() {
        let draftActual = store.draft
        let estilosPermitidos = EstiloDemanda.allCases.map(\.rawValue)
        let peticionPlan = PeticionPlanEditorial(
            draft: draftActual,
            styles: estilosPermitidos,
            formats: LayoutPlan.formats
        )
        guard peticionPlan.paragraphCount > 0 else {
            avisar("Escribe al menos un párrafo antes de pedir una propuesta.", esError: true)
            return
        }

        consultando = true
        propuesta = nil
        aceptarTituloPropuesto = false
        mensaje = nil

        Task { @MainActor in
            defer { consultando = false }
            do {
                let urlPlan = Self.servidorBase.appendingPathComponent("plan")
                var solicitudPlan = URLRequest(url: urlPlan, timeoutInterval: 10)
                solicitudPlan.httpMethod = "POST"
                solicitudPlan.setValue("application/json", forHTTPHeaderField: "Content-Type")
                solicitudPlan.httpBody = try JSONEncoder().encode(peticionPlan)

                let (datosPlan, respuestaPlan) = try await URLSession.shared.data(for: solicitudPlan)
                guard let httpPlan = respuestaPlan as? HTTPURLResponse else {
                    throw ErrorSugerencia.respuestaNoValida
                }

                if httpPlan.statusCode == 404 {
                    // Compatibilidad con un servidor anterior que solo expone /sugerir.
                    try await consultarSugerenciaSimple(draft: draftActual, estilos: estilosPermitidos)
                    return
                }

                guard httpPlan.statusCode == 200 else {
                    throw ErrorSugerencia.respuestaNoValida
                }

                let planRecibido = try JSONDecoder().decode(RespuestaPlanEditorial.self, from: datosPlan)
                let layout = planRecibido.layoutPlan
                guard layout.isValid(for: draftActual, styles: estilosPermitidos) else {
                    throw ErrorSugerencia.respuestaNoValida
                }

                let textoCita = layout.pullQuoteText(in: draftActual, styles: estilosPermitidos)
                let cifras = planRecibido.cifrasVerificadas(en: draftActual.sources)
                let grafica = planRecibido.construirGraficaActiva(en: draftActual.paragraphs)

                propuesta = PropuestaEnRevision(
                    style: planRecibido.style,
                    format: planRecibido.format,
                    chronologyAfterParagraph: planRecibido.chronologyAfterParagraph,
                    plan: planRecibido,
                    textoCitaLeido: textoCita,
                    cifrasVerificadas: cifras,
                    graficaPropuesta: grafica
                )
                avisar("Revisa el plan del director editorial antes de aplicarlo.")
            } catch let error as URLError where error.code == .timedOut {
                avisar("No se pudo obtener una propuesta (tardó más de 10 segundos). Puedes elegir estilo, formato y cronología a mano.", esError: true)
            } catch {
                avisar("No se pudo obtener una propuesta. Puedes elegir estilo, formato y cronología a mano.", esError: true)
            }
        }
    }

    @MainActor
    private func consultarSugerenciaSimple(draft: Draft, estilos: [String]) async throws {
        let peticion = SuggestionRequest(draft: draft, styles: estilos)
        let urlSugerir = Self.servidorBase.appendingPathComponent("sugerir")
        var solicitud = URLRequest(url: urlSugerir, timeoutInterval: 10)
        solicitud.httpMethod = "POST"
        solicitud.setValue("application/json", forHTTPHeaderField: "Content-Type")
        solicitud.httpBody = try JSONEncoder().encode(peticion)

        let (datos, respuesta) = try await URLSession.shared.data(for: solicitud)
        guard let http = respuesta as? HTTPURLResponse, http.statusCode == 200 else {
            throw ErrorSugerencia.respuestaNoValida
        }
        let decodificada = try JSONDecoder().decode(SuggestionResponse.self, from: datos)
        guard decodificada.isValid(for: peticion) else {
            throw ErrorSugerencia.respuestaNoValida
        }
        propuesta = PropuestaEnRevision(
            style: decodificada.style,
            format: nil,
            chronologyAfterParagraph: decodificada.chronologyAfterParagraph,
            plan: nil,
            textoCitaLeido: nil,
            cifrasVerificadas: [],
            graficaPropuesta: nil
        )
        avisar("Revisa la propuesta antes de aplicarla.")
    }

    private func aplicar(_ revision: PropuestaEnRevision) {
        maquetar()
        let cantidadParrafos = parrafosMaquetados.count

        if let estiloPropuesto = EstiloDemanda(rawValue: revision.style) {
            estilo = estiloPropuesto
        }
        if let formatoRaw = revision.format, let formatoPropuesto = FormatoPagina(rawValue: formatoRaw) {
            formato = formatoPropuesto
        }
        cronologiaDespuesDeParrafo = min(
            revision.chronologyAfterParagraph,
            max(cantidadParrafos - 1, 0)
        )

        if let plan = revision.plan {
            if let pq = plan.pullQuote, let textoCita = revision.textoCitaLeido {
                let candidata = CitaDestacadaActiva(pullQuote: pq, textoEsperado: textoCita)
                citaActiva = candidata.resolver(en: parrafosMaquetados) != nil ? candidata : nil
            } else {
                citaActiva = nil
            }
            cifrasActivas = revision.cifrasVerificadas
            graficaActiva = revision.graficaPropuesta?.resolver(en: parrafosMaquetados) != nil ? revision.graficaPropuesta : nil
            tituloCuadro = (!plan.exhibitTitle.isEmpty && aceptarTituloPropuesto) ? plan.exhibitTitle : ""
        } else {
            citaActiva = nil
            cifrasActivas = []
            graficaActiva = nil
            tituloCuadro = ""
        }

        self.propuesta = nil
        avisar("Plan editorial aplicado.")
    }

    private func avisar(_ texto: String, esError: Bool = false) {
        mensaje = texto
        mensajeEsError = esError
    }

    private enum ErrorSugerencia: Error {
        case respuestaNoValida
    }
}
