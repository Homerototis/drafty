import DraftyCore
import SwiftUI

/// Vista de demanda (Modelo B): demanda maquetada, notas numeradas y
/// enlazadas, cronología con referencias, cinco estilos con rejilla,
/// sistema de calor por hecho, glosas laterales, propuesta de IA con
/// revisión del abogado y exportación a PDF.
///
/// La maquetación corre cuando se pide: el documento muestra la última
/// foto maquetada del borrador y avisa si hay cambios sin maquetar. Los
/// ajustes de diseño (estilo, alineación, glosas, cronología) se aplican
/// sobre esa foto sin volver a leer el borrador.
///
/// No escribe en `store.text`: todo el estado vive en esta vista.
struct PresentationPane: View {
    @EnvironmentObject private var store: DraftyStore

    @State private var estilo: EstiloDemanda = .editorial
    @State private var alineacion: AlineacionTexto = .izquierda
    @State private var cronologiaDespuesDeParrafo: Int?
    @State private var mostrarCalor = true
    @State private var mostrarGlosas = true
    @State private var maquetado: RenderedDraft?
    @State private var textoMaquetado = ""
    @State private var propuesta: SuggestionResponse?
    @State private var consultando = false
    @State private var mensaje: String?
    @State private var mensajeEsError = false

    /// Dirección del endpoint del Modelo C. Vive en una sola constante, como
    /// pide el contrato.
    private static let endpoint = URL(string: "http://localhost:8787/sugerir")!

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
            GeometryReader { geometria in
                ScrollView {
                    if let maquetado {
                        documento(rendered: maquetado, ancho: geometria.size.width - 32, paraPDF: false)
                            .padding(16)
                    }
                }
            }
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

    private func documento(rendered: RenderedDraft, ancho: CGFloat, paraPDF: Bool) -> DemandaDocumento {
        DemandaDocumento(
            rendered: rendered,
            sources: store.sources,
            estilo: estilo,
            alineacion: alineacion,
            cronologiaDespuesDeParrafo: cronologiaDespuesDeParrafo,
            mostrarCalor: mostrarCalor && !paraPDF,
            mostrarGlosas: mostrarGlosas,
            anchoDisponible: ancho
        )
    }

    /// Corre la maquetación: toma la foto actual del borrador.
    private func maquetar() {
        maquetado = store.draft.rendered()
        textoMaquetado = store.text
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
                    avisar("Documento maquetado.")
                }
                .buttonStyle(.borderedProminent)
                Button("Guardar como PDF") {
                    exportarPDF()
                }
            }
            HStack(spacing: 8) {
                Picker("Estilo", selection: $estilo) {
                    ForEach(EstiloDemanda.allCases) { estilo in
                        Text(estilo.etiqueta).tag(estilo)
                    }
                }
                .fixedSize()
                Picker("Alineación", selection: $alineacion) {
                    ForEach(AlineacionTexto.allCases) { alineacion in
                        Text(alineacion.etiqueta).tag(alineacion)
                    }
                }
                .pickerStyle(.segmented)
                .fixedSize()
                Spacer()
            }
            HStack(spacing: 12) {
                Toggle("Calor de hechos", isOn: $mostrarCalor)
                Toggle("Glosas", isOn: $mostrarGlosas)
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
                    sugerirPresentacion()
                } label: {
                    if consultando {
                        ProgressView()
                            .controlSize(.small)
                    }
                    Text("Sugerir presentación")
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
                let color = nivel.0
                let etiqueta = nivel.1
                HStack(spacing: 3) {
                    Circle()
                        .fill(color)
                        .frame(width: 8, height: 8)
                    Text(etiqueta)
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
            avisar("Cronología retirada.")
        }
    }

    private func bandaPropuesta(_ propuesta: SuggestionResponse) -> some View {
        HStack(spacing: 8) {
            Text("Propuesta: estilo \(EstiloDemanda(rawValue: propuesta.style)?.etiqueta ?? propuesta.style), con la cronología después del párrafo \(propuesta.chronologyAfterParagraph + 1).")
                .font(.callout)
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
        .padding(12)
        .background(Color.accentColor.opacity(0.12))
    }

    // MARK: - PDF

    private func exportarPDF() {
        let rendered = maquetado ?? store.draft.rendered()
        do {
            let vista = documento(
                rendered: rendered,
                ancho: ExportadorPDF.anchoHoja,
                paraPDF: true
            )
            if try ExportadorPDF.guardar(vista) {
                avisar("PDF guardado.")
            }
        } catch {
            avisar("No se pudo guardar el PDF.", esError: true)
        }
    }

    // MARK: - Propuesta de IA

    /// Pide una propuesta al endpoint. La propuesta no se aplica sola: el
    /// abogado la revisa y decide. Si algo falla, la vía manual sigue
    /// disponible, como manda el corte del minuto 115.
    private func sugerirPresentacion() {
        let peticion = SuggestionRequest(
            draft: store.draft,
            styles: EstiloDemanda.allCases.map(\.rawValue)
        )
        guard peticion.paragraphCount > 0 else {
            avisar("Escribe al menos un párrafo antes de pedir una propuesta.", esError: true)
            return
        }
        consultando = true
        propuesta = nil
        mensaje = nil
        Task { @MainActor in
            defer { consultando = false }
            do {
                var solicitud = URLRequest(url: Self.endpoint, timeoutInterval: 10)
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
                propuesta = decodificada
                avisar("Revisa la propuesta antes de aplicarla.")
            } catch let error as URLError where error.code == .timedOut {
                avisar("No se pudo obtener una propuesta (tardó más de 10 segundos). Puedes elegir el estilo e insertar la cronología a mano.", esError: true)
            } catch {
                avisar("No se pudo obtener una propuesta. Puedes elegir el estilo e insertar la cronología a mano.", esError: true)
            }
        }
    }

    private func aplicar(_ propuesta: SuggestionResponse) {
        let cantidadParrafos = store.draft.paragraphs.count
        if let estiloPropuesto = EstiloDemanda(rawValue: propuesta.style) {
            estilo = estiloPropuesto
        }
        cronologiaDespuesDeParrafo = min(
            propuesta.chronologyAfterParagraph,
            max(cantidadParrafos - 1, 0)
        )
        self.propuesta = nil
        avisar("Propuesta aplicada.")
    }

    private func avisar(_ texto: String, esError: Bool = false) {
        mensaje = texto
        mensajeEsError = esError
    }

    private enum ErrorSugerencia: Error {
        case respuestaNoValida
    }
}
