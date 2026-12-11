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

- **Versión web:** permite recorrer la demo completa: citar en el cursor, volver al fragmento desde la nota, insertar la cronología, cambiar de estilo e imprimir a PDF. Tiene ocho estilos de documento: el de la casa, con portada, índice automático, cifras destacadas y espacio para imágenes; cinco construidos sobre una rejilla; uno de lectura accesible; y uno que el usuario define desde un menú. El estilo editorial lleva glosas al margen, cajas de texto y cuadros. Se pueden añadir fuentes en vivo desde internet, desde la computadora (Word o texto) o desde Google Drive, cada una con su origen y su enlace. Abre con el caso de un club ficticio que responde un requerimiento de información; `ejemplos/requerimiento-simulado.docx` es un requerimiento inventado, marcado como simulado, para probar la carga. «Sugerir presentación» necesita el servidor de IA en marcha; sin él, la página avisa y deja la cronología manual.
- **App para Mac:** editor con cita en el cursor, vista de demanda con cinco estilos, glosas, cronología y exportación a PDF. Compila y abre en macOS. Todavía trabaja con las tres fuentes del caso de ejemplo.

La versión web tiene una prueba automática que recorre la demo en un navegador sin ventana. Necesita Node y Playwright:

```bash
node pruebas/web-demo.js
```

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
| Presentación | Antigravity | `drafty/presentacion` |
| Apoyo | Gemini | `drafty/apoyo` |

El reparto, el contrato, el flujo de ramas y el registro de entregas están en [`AGENTS.md`](AGENTS.md), que es el documento central de coordinación. `CLAUDE.md` y `GEMINI.md` solo remiten a él.

## Motor editorial local

Con Swift y Typst 0.15 en el PATH, ejecuta:

```bash
swift build
node servidor/editorial.js
```

Abre <http://127.0.0.1:8788> y despliega **Proyecto y motor editorial**. Puedes guardar o abrir un proyecto JSON y pulsar **Maquetar PDF** para ver el resultado con el plan validado. El plan predeterminado funciona localmente. **Pedir plan a la IA** usa la configuración de Anthropic en el servidor existente y envía el texto y los extractos para proponer una composición. Los cambios de texto se aceptan uno por uno.

Desde terminal, un ejemplo con datos ficticios:

```bash
swift run DraftyEditorial pdf pruebas/fixtures/proyecto-editorial.json pruebas/fixtures/plan-editorial.json /tmp/drafty-demo.pdf
```

Para conectar un cliente MCP por stdio, configura el comando `node` con estos argumentos:

```text
servidor/editorial-mcp.js pruebas/fixtures/proyecto-editorial.json /ruta/a/propuesta.json
```

El cliente lee solo ese proyecto y puede guardar un plan válido en el archivo de propuesta indicado. Abre ese archivo desde **Abrir plan**, revísalo y apruébalo para maquetar. Oficio usa por ahora 612 × 1008 pt, la medida Legal estadounidense.

## Licencia

[MIT](LICENSE).
