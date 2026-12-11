import DraftyCore
import SwiftUI

/// Vista de demanda (Modelo B): demanda maquetada desde
/// `store.draft.rendered()`, notas numeradas y enlazadas, cronología con
/// referencias, estilos `clasico` y `moderno`, propuesta de IA con revisión
/// del abogado y exportación a PDF.
///
/// No escribe en `store.text`: el estilo elegido, la posición de la
/// cronología y la propuesta pendiente viven en el estado de esta vista.
struct PresentationPane: View {
    @EnvironmentObject private var store: DraftyStore

    @State private var estilo: EstiloDemanda = .clasico
    @State private var cronologiaDespuesDeParrafo: Int?
    @State private var propuesta: SuggestionResponse?
    @State private var consultando = false
    @State private var mensaje: String?
    @State private var mensajeEsError = false

    /// Dirección del endpoint del Modelo C. Vive en una sola constante, como
    /// pide el contrato.
    private static let endpoint = URL(string: "http://localhost:8787/sugerir")!

    var body: some View {
        let rendered = store.draft.rendered()
        VStack(alignment: .leading, spacing: 0) {
            controles(cantidadParrafos: rendered.paragraphs.count)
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
            ScrollView {
                documento(rendered: rendered)
                    .padding(16)
            }
            .background(Color(nsColor: .underPageBackgroundColor))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .environment(\.openURL, OpenURLAction { url in
            // Las llamadas de nota enlazan a drafty://fuente/<id>; al
            // pulsarlas se abre la fuente en el panel del editor.
            guard url.scheme == "drafty", url.host == "fuente" else {
                return .systemAction
            }
            _ = store.openSource(url.lastPathComponent)
            return .handled
        })
    }

    private func documento(rendered: RenderedDraft) -> DemandaDocumento {
        DemandaDocumento(
            rendered: rendered,
            sources: store.sources,
            estilo: estilo,
            cronologiaDespuesDeParrafo: cronologiaDespuesDeParrafo
        )
    }

    // MARK: - Controles

    private func controles(cantidadParrafos: Int) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text("Vista de demanda")
                    .font(.headline)
                Spacer()
                Button("Guardar como PDF") {
                    exportarPDF()
                }
                .buttonStyle(.borderedProminent)
            }
            HStack(spacing: 8) {
                Picker("Estilo", selection: $estilo) {
                    ForEach(EstiloDemanda.allCases) { estilo in
                        Text(estilo.etiqueta).tag(estilo)
                    }
                }
                .pickerStyle(.segmented)
                .fixedSize()
                Button(cronologiaDespuesDeParrafo == nil ? "Insertar cronología" : "Quitar cronología") {
                    alternarCronologia(cantidadParrafos: cantidadParrafos)
                }
                Spacer()
            }
            HStack(spacing: 8) {
                if cronologiaDespuesDeParrafo != nil, cantidadParrafos > 0 {
                    Picker("Después del párrafo", selection: selectorCronologia) {
                        ForEach(0..<cantidadParrafos, id: \.self) { indice in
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

    private var selectorCronologia: Binding<Int> {
        Binding(
            get: { cronologiaDespuesDeParrafo ?? 0 },
            set: { cronologiaDespuesDeParrafo = $0 }
        )
    }

    private func alternarCronologia(cantidadParrafos: Int) {
        if cronologiaDespuesDeParrafo == nil {
            cronologiaDespuesDeParrafo = max(cantidadParrafos - 1, 0)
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
        do {
            if try ExportadorPDF.guardar(documento(rendered: store.draft.rendered())) {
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
        // El borrador pudo cambiar mientras se revisaba la propuesta.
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
