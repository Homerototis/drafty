import DraftyCore
import SwiftUI

/// Arte geométrico vectorial paramétrico para la portada y divisores del estilo
/// `casa`. Dibuja formas con `Canvas` nativo (sin imágenes empaquetadas, cero
/// consumo extra de RAM y resolución vectorial en PDF).
struct IlustracionGeometricaView: View {
    let estilo: EstiloDemanda

    var body: some View {
        Canvas { context, size in
            let w = size.width
            let h = size.height

            let azulRey = Color(red: 0.03, green: 0.20, blue: 0.68)
            let azulMedio = Color(red: 0.08, green: 0.42, blue: 0.92)
            let azulClaro = Color(red: 0.44, green: 0.76, blue: 0.98)
            let turquesa = estilo.colorTurquesaEditorial
            let magenta = estilo.colorMagentaEditorial
            let trazo = Color(red: 0.02, green: 0.08, blue: 0.24)

            // Fondo azul rey base
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(azulRey))

            // Cuadrícula sutil en cuadrante inferior izquierdo
            let paso: CGFloat = max(min(w, h) / 10, 14)
            var gridPath = Path()
            var x: CGFloat = 0
            while x <= w * 0.55 {
                gridPath.move(to: CGPoint(x: x, y: h * 0.45))
                gridPath.addLine(to: CGPoint(x: x, y: h))
                x += paso
            }
            var y: CGFloat = h * 0.45
            while y <= h {
                gridPath.move(to: CGPoint(x: 0, y: y))
                gridPath.addLine(to: CGPoint(x: w * 0.55, y: y))
                y += paso
            }
            context.stroke(gridPath, with: .color(azulMedio.opacity(0.45)), lineWidth: 1)

            // Gran arco turquesa diagonal
            var arcoTurquesa = Path()
            arcoTurquesa.move(to: CGPoint(x: 0, y: h * 0.18))
            arcoTurquesa.addQuadCurve(
                to: CGPoint(x: w * 0.86, y: h),
                control: CGPoint(x: w * 0.62, y: h * 0.22)
            )
            arcoTurquesa.addLine(to: CGPoint(x: w, y: h))
            arcoTurquesa.addLine(to: CGPoint(x: w, y: 0))
            arcoTurquesa.addLine(to: CGPoint(x: 0, y: 0))
            arcoTurquesa.closeSubpath()
            context.fill(arcoTurquesa, with: .color(azulMedio))

            // Semicírculo magenta superior derecho
            let radioMagenta = min(w, h) * 0.34
            let centroMagenta = CGPoint(x: w * 0.78, y: h * 0.26)
            let circuloMagenta = Path(
                ellipseIn: CGRect(
                    x: centroMagenta.x - radioMagenta,
                    y: centroMagenta.y - radioMagenta,
                    width: radioMagenta * 2,
                    height: radioMagenta * 2
                )
            )
            context.fill(circuloMagenta, with: .color(magenta))
            context.stroke(circuloMagenta, with: .color(trazo), lineWidth: 1.5)

            // Lente / ojo central concéntrico (guiño a los informes ejecutivos)
            let centro = CGPoint(x: w * 0.42, y: h * 0.54)
            let radios: [(CGFloat, Color)] = [
                (min(w, h) * 0.34, turquesa),
                (min(w, h) * 0.24, azulClaro),
                (min(w, h) * 0.15, azulRey),
                (min(w, h) * 0.07, .white),
            ]
            for (r, col) in radios {
                let rect = CGRect(x: centro.x - r, y: centro.y - r, width: r * 2, height: r * 2)
                let p = Path(ellipseIn: rect)
                context.fill(p, with: .color(col))
                context.stroke(p, with: .color(trazo), lineWidth: 1.5)
            }

            // Red de nodos blancos conectados (trazabilidad de fuentes)
            let nodos: [CGPoint] = [
                CGPoint(x: w * 0.14, y: h * 0.24),
                CGPoint(x: w * 0.28, y: h * 0.18),
                CGPoint(x: w * 0.22, y: h * 0.40),
                CGPoint(x: w * 0.68, y: h * 0.72),
                CGPoint(x: w * 0.84, y: h * 0.62),
                CGPoint(x: w * 0.80, y: h * 0.84),
            ]
            var conexiones = Path()
            conexiones.move(to: nodos[0])
            conexiones.addLine(to: nodos[1])
            conexiones.addLine(to: nodos[2])
            conexiones.addLine(to: centro)
            conexiones.addLine(to: nodos[3])
            conexiones.addLine(to: nodos[4])
            conexiones.move(to: nodos[3])
            conexiones.addLine(to: nodos[5])
            context.stroke(conexiones, with: .color(.white.opacity(0.8)), lineWidth: 1.4)

            for punto in nodos {
                let nodoRect = CGRect(x: punto.x - 4.5, y: punto.y - 4.5, width: 9, height: 9)
                context.fill(Path(ellipseIn: nodoRect), with: .color(.white))
                context.stroke(Path(ellipseIn: nodoRect), with: .color(trazo), lineWidth: 1.3)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: estilo.radioGlosa))
    }
}

/// Línea de tiempo vectorial dentro del Cuadro 1 (cronología de hechos).
/// Dibuja riel horizontal, nodos numerados y tarjetas compactas con fecha y enlace a fuente.
struct LineaTiempoVectorialView: View {
    let hechos: [ChronologyFact]
    let sources: [Source]
    let estilo: EstiloDemanda

    var body: some View {
        if !hechos.isEmpty {
            VStack(alignment: .leading, spacing: estilo.unidad) {
                HStack(alignment: .top, spacing: estilo.unidad * 1.5) {
                    ForEach(Array(hechos.enumerated()), id: \.element.id) { indice, hecho in
                        VStack(alignment: .leading, spacing: 5) {
                            HStack(spacing: 0) {
                                ZStack {
                                    Circle()
                                        .fill(estilo.colorAcento)
                                        .frame(width: 20, height: 20)
                                    Text("\(indice + 1)")
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundStyle(.white)
                                }
                                Rectangle()
                                    .fill(
                                        indice < hechos.count - 1
                                            ? estilo.colorAcento.opacity(0.45)
                                            : Color.clear
                                    )
                                    .frame(height: 2)
                                    .frame(maxWidth: .infinity)
                            }
                            Text(hecho.date)
                                .font(estilo.fuenteGlosa.weight(.bold))
                                .foregroundStyle(estilo.colorAcento)
                            Text(hecho.summary)
                                .font(estilo.fuenteGlosa)
                                .foregroundStyle(.primary)
                                .fixedSize(horizontal: false, vertical: true)
                            enlaceFuente(id: hecho.sourceID)
                                .font(estilo.fuenteGlosa)
                        }
                        .frame(maxWidth: .infinity, alignment: .topLeading)
                    }
                }
            }
            .padding(.vertical, estilo.unidad * 0.75)
        }
    }

    @ViewBuilder
    private func enlaceFuente(id: String) -> some View {
        if let fuente = sources.first(where: { $0.id == id }) {
            Text(textoEnlazadoFuente(fuente))
        } else {
            Text(id).foregroundStyle(.red)
        }
    }

    private func textoEnlazadoFuente(_ fuente: Source) -> AttributedString {
        var attr = AttributedString("\(fuente.title), p. \(fuente.page)")
        attr.link = URL(string: "drafty://fuente/\(fuente.id)")
        return attr
    }
}

/// Cuadro comparativo de barras horizontales para cantidades literales del borrador.
/// Calcula las proporciones y, si son dos cantidades, la diferencia rotulada como calculada por Drafty.
struct GraficaBarrasEditorialView: View {
    let barras: [BarraCantidadResuelta]
    let numeroCuadro: Int
    let estilo: EstiloDemanda

    private var maximo: Double {
        max(barras.map(\.valorNumerico).max() ?? 1, 1)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: estilo.unidad * 0.75) {
            HStack {
                if estilo == .casa {
                    Text("CUADRO \(numeroCuadro)")
                        .font(.system(size: 9.5, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2.5)
                        .background(Capsule().fill(estilo.colorAcento))
                } else {
                    Text(estilo.usaMayusculas ? "CUADRO \(numeroCuadro)" : "Cuadro \(numeroCuadro)")
                        .font(estilo.fuenteGlosa.weight(.bold))
                        .foregroundStyle(estilo.colorAcento)
                }
                Spacer()
            }

            Text("Comparación de cantidades citadas en el borrador")
                .font(estilo.fuenteEncabezado)

            if barras.count == 2 {
                let diff = abs(barras[0].valorNumerico - barras[1].valorNumerico)
                let formatoDiff = NumberFormatter.localizedString(from: NSNumber(value: diff), number: .decimal)
                Text("Diferencia (calculada por Drafty): \(formatoDiff)")
                    .font(estilo.fuenteGlosa.weight(.bold))
                    .foregroundStyle(estilo.colorAcento)
            }

            VStack(alignment: .leading, spacing: 8) {
                ForEach(Array(barras.enumerated()), id: \.offset) { idx, barra in
                    VStack(alignment: .leading, spacing: 3) {
                        HStack {
                            Text(barra.rotulo)
                                .font(estilo.fuenteGlosa.weight(.semibold))
                            Spacer()
                            Text(barra.cantidadLiteral)
                                .font(estilo.fuenteNota.weight(.bold))
                                .monospacedDigit()
                        }
                        GeometryReader { geo in
                            let proporcion = CGFloat(barra.valorNumerico / maximo)
                            RoundedRectangle(cornerRadius: 2)
                                .fill(colorBarra(indice: idx))
                                .frame(width: max(geo.size.width * proporcion, 6), height: 12)
                        }
                        .frame(height: 12)
                    }
                }
            }
            .padding(.vertical, 4)

            Text("Fuente: cantidades tomadas literalmente del borrador.")
                .font(.system(size: 9.5))
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, estilo.unidad * 0.5)
    }

    private func colorBarra(indice: Int) -> Color {
        switch indice % 4 {
        case 0: return estilo.colorAcento
        case 1: return estilo.colorAcentoSecundario
        case 2: return estilo.colorTurquesaEditorial
        default: return estilo.colorMagentaEditorial
        }
    }
}

/// Rejilla visual del raster (`estilo.unidad`) como ayuda opcional en pantalla.
/// Nunca se imprime en el PDF.
struct FondoRejillaView: View {
    let paso: CGFloat
    let color: Color

    var body: some View {
        Canvas { context, size in
            guard paso >= 4 else { return }
            var path = Path()
            var y: CGFloat = 0
            while y <= size.height {
                path.move(to: CGPoint(x: 0, y: y))
                path.addLine(to: CGPoint(x: size.width, y: y))
                y += paso
            }
            var x: CGFloat = 0
            while x <= size.width {
                path.move(to: CGPoint(x: x, y: 0))
                path.addLine(to: CGPoint(x: x, y: size.height))
                x += paso * 4
            }
            context.stroke(path, with: .color(color.opacity(0.11)), lineWidth: 0.6)
        }
        .allowsHitTesting(false)
    }
}
