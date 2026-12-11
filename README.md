# Drafty

Drafty es una aplicación para elaborar documentos en la que la maquetación se delega a un sistema de diseño. Esta primera versión es un editor jurídico con fuentes a la vista. El abogado redacta su escrito junto a los documentos del expediente, cita un fragmento con un clic y puede volver desde cada cita al pasaje exacto que la respalda. El resultado se revisa como una demanda maquetada, con notas numeradas y una cronología de hechos, y se exporta a PDF.

Hay dos versiones: una app nativa para Mac, escrita en SwiftUI, que es la principal, y una versión web en un solo archivo.

Es un proyecto de hackatón, construido en 180 minutos. El caso de la demo y sus tres documentos son ficticios.

## Cómo abrirlo

### Versión web

Abre `index.html` en cualquier navegador. No necesita instalación ni conexión.

### App para Mac

Hace falta una Mac con macOS 14 o superior y Xcode 15 o superior. No hay dependencias de terceros.

```bash
git clone https://github.com/Homerototis/drafty.git
```

```bash
cd drafty
```

```bash
swift run Drafty
```

También se puede abrir `Package.swift` con Xcode y ejecutar el esquema `Drafty`. Las pruebas del núcleo se lanzan con `swift test`.

## Recorrido de la demo

1. Escribe una frase en medio del borrador e inserta la cita del acuse al final de esa frase.
2. Abre la nota en la vista de demanda y comprueba que enfoca el pasaje «Recibido el 9 de mayo».
3. Inserta la cronología y abre el acuse desde su fila.
4. Exporta a PDF y comprueba que aparecen el argumento, las notas con página y la cronología.

## Estado

El repositorio contiene el núcleo de la aplicación, con sus pruebas, y el esqueleto de la interfaz en sus dos versiones. El núcleo resuelve el token de cita, la inserción en el cursor y la numeración de notas. Citar desde el panel, la vista de demanda, la cronología y el PDF están pendientes de implementar. El recorrido de arriba describe el objetivo y todavía no se puede completar.

## Cómo está hecho

- **Nativo y ligero.** La app para Mac usa SwiftUI con los controles del sistema, sin vistas web ni librerías de terceros. El consumo de memoria es una meta del producto y se mide en cada versión estable.
- **El contrato es código.** `DraftyCore` solo usa Foundation y define el modelo, el token de cita y la numeración de notas. La interfaz de la app no repite esa lógica, y la versión web sigue las mismas reglas.
- **El borrador no se toca.** Las citas viajan como tokens `[[id]]` dentro del texto. La maquetación, la cronología y el estilo se calculan aparte.

## Cómo se construye

Cuatro modelos de código trabajan en el proyecto, cada uno en su rama y en sus carpetas, con una persona que decide el alcance. El integrador construye además la versión web.

| Rol | Agente | Rama |
| --- | --- | --- |
| Integrador | Claude | `main` |
| Editor | Codex | `drafty/editor` |
| Presentación | Muse | `drafty/presentacion` |
| Apoyo | Gemini | `drafty/apoyo` |

El reparto, el contrato, el flujo de ramas y el registro de entregas están en [`AGENTS.md`](AGENTS.md), que es el documento central de coordinación. `CLAUDE.md` y `GEMINI.md` solo remiten a él.

## Licencia

[MIT](LICENSE).
