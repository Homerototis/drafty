# Drafty · documento central de coordinación

Drafty es un editor jurídico con fuentes a la vista. Tiene dos versiones: la app nativa para Mac, escrita en SwiftUI, que es la principal, y una versión web en un solo archivo. En la demo, el abogado redacta, cita un fragmento de un acuse, vuelve a ese pasaje desde la cita y revisa una demanda maquetada con una cronología. Hay 180 minutos, cuatro agentes de código y una persona que decide.

Este archivo es la única fuente de verdad sobre el reparto, el contrato, el flujo de ramas y el estado. Codex lo carga por nombre. Claude y Gemini lo cargan a través de `CLAUDE.md` y `GEMINI.md`, que solo apuntan aquí. Antigravity lo lee al empezar porque su encargo se lo pide. El `README.md` es la portada para quien evalúa el repositorio y no repite el contrato.

## Cómo usar este documento

- Léelo completo al empezar y otra vez cada vez que retomes el trabajo.
- Solo el integrador lo edita, y solo en `main`. Si necesitas un cambio, pídelo al integrador antes de aplicarlo en tu código.
- La versión vigente es siempre la de `main` en el remoto:

  ```bash
  git fetch origin
  git show origin/main:AGENTS.md
  ```

- Los cambios que afectan a más de un agente quedan anotados en «Cambios de contrato», al final.

## Situación actual

Actualizado por el integrador a las 22:32 UTC (16:32 en México). Versión de la demo: la que está en `main`.

- **`main` está cerrada para la demo.** No se integra ninguna rama más antes de la entrega.
- **Recorrido del video: la versión web, y solo ella.** Homero maqueta una demanda oral mercantil real, cargada en vivo en `index.html?caso=libre`. Ese caso abre en blanco, con el juzgado y la vía propuestos en el encabezado, y no guarda nada. Nada de ese asunto está en el repositorio.
- **Recorrido reproducible para quien evalúe:** `index.html?caso=cna`, con `ejemplos/requerimiento-simulado.docx`. Sus pasos están en el `README.md`. Para la gráfica de barras, `index.html?caso=adeudo`.
- **La app para Mac es respaldo**, no segundo recorrido. Compila y abre, pero trabaja con el caso de ejemplo y no tiene las novedades de la versión web.
- **IA:** el director editorial (`POST /plan`) respondió con una credencial real en la prueba de Homero. El resumen de documentos (`POST /procesar`) no se ha confirmado con credencial real. Si la IA falla al grabar, se salta ese paso; la página avisa y lo demás funciona.
- **No se afirma en la demo:** el justificado completo de la app para Mac, que no funciona en SwiftUI, ni la cifra de memoria, que el integrador no ha medido.
- **Ramas publicadas y no integradas**, sin probar por el integrador: `drafty/presentacion` (director editorial, formatos y gráficas en la app para Mac), `drafty/apoyo` (servidor MCP por stdio y motor de composición con Typst) y `drafty/motor-editorial` (Typst). El integrador solo comprobó que cada una toca su carpeta y que los archivos del servidor tienen sintaxis válida. Quedan para después de la entrega.
- **Entrega:** el video y el repositorio se entregan antes de las 23:00 UTC (17:00).

## Reparto

Cada agente trabaja en su rama y solo dentro de sus carpetas.

| Rol | Agente | Rama | Qué le pertenece | Entrega |
| --- | --- | --- | --- | --- |
| Integrador | Claude | `main` | `Package.swift`, `Sources/DraftyCore/`, `Sources/Drafty/App/`, `Tests/`, `index.html`, `pruebas/` y este documento | Fija el punto de partida, registra cambios de contrato, integra las ramas y prueba la demo completa. Construye la versión web. |
| Modelo A · Editor | Codex | `drafty/editor` | `Sources/Drafty/Editor/` | Borrador, panel con las tres fuentes ficticias, botón «Citar aquí» y retorno al fragmento citado. Conserva el cursor al pulsar el botón y los identificadores de las fuentes al editar. |
| Modelo B · Presentación | Antigravity | `drafty/presentacion` | `Sources/Drafty/Presentacion/` | Vista de demanda, notas numeradas y enlazadas, cronología con referencias y exportación a PDF. Incorpora la propuesta de IA si el endpoint está disponible dentro del plazo. |
| Modelo C · Apoyo | Gemini | `drafty/apoyo` | `servidor/` | Endpoint de IA para «Sugerir presentación», publicado antes del minuto 100. Revisa las entregas de A y B contra el contrato y pasa los hallazgos al integrador. Compila y abre la app en la Mac después de cada integración. |

Homero decide el alcance, arranca las sesiones de Codex, Antigravity y Gemini, y pasa los mensajes entre los cuatro.

## Dos versiones

- **App para Mac.** Es la versión principal y la que se ensaya. La construyen los modelos A y B en SwiftUI. Todo lo que este documento dice sobre carpetas, `DraftyStore` y compilación se refiere a ella.
- **Versión web.** Es `index.html`, un solo archivo sin dependencias ni compilación que se abre en cualquier navegador. La construye el integrador, que puede probarla en su propio entorno. Sirve para que quien no tenga una Mac pueda recorrer la demo.
- Las dos siguen el mismo contrato de datos: el token `[[id]]`, los tres IDs de las fuentes, la numeración de notas, los hechos de la cronología y el endpoint de IA. Si cambia una regla, cambia en las dos, y el integrador lo anota en «Cambios de contrato».
- Si el tiempo aprieta, manda la app para Mac. El integrador no retrasa una integración por avanzar la versión web.

## Reglas de trabajo

- La app es un paquete de Swift sin dependencias de terceros. Se compila con Xcode 15 o superior y corre en macOS 14 o superior.
- El sistema de diseño es el de SwiftUI: controles, tipografías, colores y espaciados del sistema. No se construye un tema propio. Los estilos de la demanda son los únicos estilos a medida.
- La app no carga recursos de red. La única llamada de red permitida es la del endpoint de IA, y la demo tiene que funcionar sin ella.
- Toda la interfaz está en español. Los datos del caso son ficticios.
- Cada agente crea y edita archivos solo en sus carpetas. Swift Package Manager recoge los archivos nuevos por sí solo, así que no hay archivo de proyecto que choque al integrar.
- Un cambio fuera de tus carpetas, o un cambio de interfaz, se propone al integrador antes de escribirlo.
- Antes de entregar, `swift build` y `swift test` terminan sin errores en tu copia. Fuera de macOS, `swift build` solo compila el núcleo y no dice nada de la interfaz: si trabajas en Linux, dilo en la entrega, y la interfaz no se da por buena hasta que alguien la compile en la Mac.

## Diseño editorial

La referencia son los informes de las grandes consultoras, como los de McKinsey. Se toman sus prácticas de maquetación, no su marca ni sus tipografías.

- **Columna de lectura corta.** El texto corrido no pasa de unos 62 caracteres por línea, con interlineado amplio. Alineado a la izquierda, sin justificar.
- **Glosas.** La fuente citada aparece al margen, junto al párrafo que la usa: número, título, página y un extracto breve. Si no hay ancho, baja debajo del párrafo.
- **Cajas de texto.** Un párrafo del borrador que empieza con `> ` se maqueta como caja destacada. El borrador conserva el `> `.
- **Cifras destacadas.** Un párrafo cuyas líneas tienen la forma `! cifra | explicación` se maqueta como una fila de números grandes con su texto debajo.
- **Glosas automáticas.** Sin que nadie cite nada, cada párrafo lleva al margen lo que él mismo invoca: los artículos de una ley («Fundamento»), las jurisprudencias («Criterio») y las cláusulas y anexos («Contrato»). El texto de la glosa se copia literalmente del párrafo.
- **Cronología del propio escrito.** Además de las fechas de los documentos, la cronología toma la primera fecha completa de cada párrafo del borrador, con la oración en que aparece.
- **Pendientes.** Las notas de trabajo entre corchetes, como `[precisar…]`, se resaltan en la hoja.
- **Encabezado del escrito.** Un formulario fija el juzgado o autoridad a la que se dirige, el juicio o vía, el expediente y las partes. Con esos datos el documento abre con su rubro. Un caso sin esos datos no muestra rubro.
- **Pruebas.** Al final del documento sale una sección «Pruebas» que lista todas las fuentes: cada documento añadido y cada fuente suelta, con su origen, su fecha, sus páginas y los párrafos del escrito que la citan. Salen todas, citadas o no; el usuario edita quitando las que no ofrece, con «Quitar», y puede restaurarlas. La lista entra en el índice.
- **PDF.** Se pueden añadir documentos PDF desde la computadora. La página cuenta sus páginas y lo muestra en el lector; el pasaje que se cita se copia del PDF y se indica su página. No se extrae el texto.
- **Títulos en mayúsculas.** Un renglón suelto, corto y todo en mayúsculas se trata como título, para que un escrito pegado tal cual forme su índice. Si el escrito abre con un título propio, no se antepone el rótulo de sección del caso.
- **Algo de Markdown.** La versión web lee en el borrador un subconjunto: títulos con `#`, `##` o `###`, listas con `- ` o `1. `, `**negritas**` y `*cursivas*`. No lee tablas, enlaces ni imágenes. `DraftyCore` y la app todavía no lo interpretan.
- **Cuadros.** La cronología va como cuadro, con etiqueta («Cuadro 1»), título y línea de fuente, y solo con filetes horizontales.
- **Jerarquía sobria.** Rótulos pequeños en versalitas, un título grande, dos familias tipográficas como máximo y un solo color de acento.
- **Entradas de párrafo.** «PRIMERO.», «SEGUNDO.» y similares se destacan como rótulo al inicio del párrafo.
- **Estilo de la casa.** Es el estilo predeterminado de la versión web (`casa`). Toma como referencia un informe de consultoría que aportó Homero: portada de formas geométricas en azul rey, azul claro, turquesa y magenta; titular enorme con serifa y en negrita, con la primera línea en azul; texto fino sin serifa en columna estrecha; índice que se arma solo con la sección, los títulos del borrador, el cuadro y las fuentes; cita destacada a gran tamaño; cifras grandes; rótulo del cuadro en pastilla; y pie con el título. Un párrafo `![descripción]` reserva el espacio de una imagen con su pie. Se imprime apaisado. Usa tipografías del sistema y dibujos hechos con CSS: no copia la marca, las tipografías ni las ilustraciones de la referencia.
- **Lectura accesible.** La versión web tiene un estilo `accesible` para personas con dislexia, baja visión o dificultades de atención. Sigue la guía de estilo de la British Dyslexia Association y el criterio 1.4.12 de WCAG: letra sin serifa de 18 px, interlineado de 1,8, separación de dos líneas entre párrafos, más aire entre letras y palabras, líneas de 60 caracteres como máximo, papel crema, sin cursivas ni mayúsculas forzadas, una sola columna y notas con un área de clic de 28 px. No es una certificación: es un estilo construido con esas pautas.
- **Mi estilo.** El usuario define su propio estilo desde un menú: letra del texto y de los títulos, color de títulos, de acento y de papel, tamaño, interlineado, ancho de columna y glosas. El menú avisa si un color contrasta poco con el papel y guarda el estilo en el navegador.

La versión web ya aplica todo esto en su estilo `editorial`, y sirve de referencia visual para la app.

## Origen de las fuentes

La demo quiere mostrar que se cita igual un documento de internet, uno de la computadora y uno de Google Drive.

- Cada fuente lleva un origen (`web`, `computadora`, `drive` o `ejemplo`) y, si lo tiene, el enlace al documento original. El origen se muestra en el panel de fuentes y en la lista final de fuentes citadas.
- En la versión web se sube el documento completo, no un fragmento: se elige el origen y se carga un archivo de Word (`.docx`) o de texto, o se pega el texto entero con su enlace. Al procesarlo, la página calcula cuántas páginas tiene, encuentra su fecha y muestra un resumen. Nadie declara la página a mano.
- Para citar, se abre el documento en el lector, se selecciona el pasaje y se pulsa «Citar selección». La página de la cita sale de dónde está el pasaje. Cada pasaje citado es una fuente con su propio ID, que cumple `[a-z0-9-]+`.
- El resumen lo da el agente (`POST /procesar`). Sin agente, se muestra el inicio del documento, rotulado como tal.
- El número de páginas es exacto si el archivo trae sus saltos de página y estimado si no; la tarjeta lo dice.
- Los datos personales de terceros no entran en el repositorio, que es público. Una fuente con datos de una persona real se añade en vivo durante la demo y no se deja precargada.
- Citar es capturar: la fuente guarda el fragmento literal tal como estaba al tomarlo, el enlace al original y la fecha de consulta. El documento no depende de que la página siga igual. La versión web ya registra la fecha de consulta y, en los archivos de la computadora, el nombre del archivo. Queda pendiente guardar una copia completa del documento y una huella que pruebe que el fragmento no cambió.
- Cada documento con fecha entra en la cronología, ordenado por fecha.
- En la app para Mac esto todavía no existe. `Source` y `DraftyStore` son del integrador; el panel para añadir fuentes es del Modelo A.
- El texto de un documento real se copia literal. Nadie redacta de memoria el contenido de un documento oficial.
- Los asuntos reales de clientes no entran en el repositorio, ni con permiso: es público. Para una demostración con un asunto real, el borrador y sus documentos se cargan en vivo en la página, que no guarda nada.

## Memoria

Que la app sea ligera en RAM es una meta del producto, no un detalle de pulido.

- Nada de vistas web ni motores de navegador (`WKWebView`). El texto se dibuja con vistas nativas.
- El borrador existe una sola vez en memoria, en `DraftyStore`. Las vistas lo leen de ahí y calculan lo que muestran; no guardan copias del texto ni de las fuentes.
- El PDF se genera cuando el usuario lo pide y no se conserva en memoria después de guardarlo.
- Sin imágenes ni tipografías empaquetadas.
- La medida se toma con el Monitor de Actividad sobre la compilación de `swift build -c release`, con el caso de la demo abierto y la vista de demanda visible. El integrador anota la cifra en «Estado» en cada versión estable.
- Objetivo provisional: menos de 100 MB. Se ajusta con la primera medición real.

## Mapa del repositorio

| Ruta | Dueño | Contenido |
| --- | --- | --- |
| `Package.swift` | Integrador | Define el núcleo, sus pruebas y la app. |
| `Sources/DraftyCore/` | Integrador | El contrato en código: modelo, token de cita, numeración de notas, caso de la demo y tipos del endpoint. Solo usa Foundation. |
| `Tests/DraftyCoreTests/` | Integrador | Pruebas del núcleo. |
| `Sources/Drafty/App/` | Integrador | `DraftyApp`, `DraftyStore` (estado compartido) y `RootView` (las tres columnas). |
| `Sources/Drafty/Editor/` | Modelo A | `EditorPane` y `SourcePane`. |
| `Sources/Drafty/Presentacion/` | Modelo B | `PresentationPane` y lo que necesite para la demanda, la cronología y el PDF. |
| `servidor/` | Modelo C | `sugerir.js`, el endpoint de IA. |
| `index.html` | Integrador | La versión web completa. |
| `pruebas/` | Integrador | `web-demo.js`, que recorre la prueba final sobre la versión web en un navegador sin ventana. |
| `ejemplos/` | Integrador | `requerimiento-simulado.docx`, un requerimiento de información ficticio y marcado como tal, para probar la carga desde la computadora. |

El esqueleto ya trae una versión mínima de cada vista: se puede escribir en el borrador, ver las fuentes y abrir una fuente desde la lista de notas. Cada dueño sustituye la suya por la completa. `RootView` espera que existan `EditorPane`, `SourcePane` y `PresentationPane`, sin parámetros; esos tres nombres no cambian.

Para compilar y abrir la app:

```bash
swift build
```

```bash
swift test
```

```bash
swift run Drafty
```

También se puede abrir `Package.swift` con Xcode y ejecutar el esquema `Drafty`.

## Contrato entre el editor y la presentación

### Interfaz

Todas las vistas reciben el mismo `DraftyStore` con `@EnvironmentObject`.

```swift
final class DraftyStore: ObservableObject {
    @Published var text: String                       // borrador, con sus tokens
    @Published private(set) var focusedSourceID: String?
    @Published private(set) var openRequest: Int      // aumenta en cada apertura
    let sources: [Source]

    var draft: Draft                                  // { text, sources }
    func openSource(_ id: String) -> Bool             // false si el ID no existe
    func cite(_ id: String, selection: NSRange) -> NSRange
}
```

Tipos del núcleo, en `DraftyCore`:

```swift
struct Source { id, title, page, excerpt }
struct Draft  { text, sources }  // .paragraphs, .source(id:), .rendered()
enum Citation { token(for:), isValidID(_:), insert(id:into:selection:) }
enum Segment  { text(String), note(number:sourceID:), unknown(token:) }
struct Note   { number, source }
struct RenderedDraft  { paragraphs: [[Segment]], notes: [Note] }
struct ChronologyFact { date, summary, sourceID }
enum DemoCase { sources, draftText, chronology, draft }
```

- Un token es `[[id]]`, donde `id` cumple `[a-z0-9-]+`. Ejemplo: `[[acuse-1]]`.
- Los párrafos del borrador se separan con una línea en blanco y se numeran desde 0.
- `Draft.rendered()` ya numera las notas por orden de primera aparición, reutiliza el número cuando se repite un ID y marca como `unknown` los tokens cuyo ID no está entre las fuentes. Nadie vuelve a implementar esa lógica en una vista.
- `Citation.insert` cuenta posiciones en unidades UTF-16, igual que `NSTextView`.
- Avisar de un cambio en el borrador no requiere nada: basta con escribir en `store.text`, y SwiftUI actualiza las vistas que lo leen.

### Fuentes

Los tres identificadores son fijos y viven en `DemoCase`. El Modelo A puede proponer al integrador retoques de títulos y extractos, pero no cambian los IDs ni la frase «Recibido el 9 de mayo», que la prueba final busca.

| ID | Título | Página | Hecho para la cronología |
| --- | --- | --- | --- |
| `oficio-1` | Oficio de requerimiento · anexo 1 | 1 | 6 de mayo. La autoridad requiere acreditar la personalidad en tres días hábiles. |
| `acuse-1` | Acuse de recepción · anexo 2 | 1 | 9 de mayo. Se presenta la respuesta al requerimiento. |
| `resolucion-1` | Resolución · anexo 3 | 2 | 12 de mayo. La autoridad tiene por no presentada la respuesta. |

### Lo que hace cada lado

Modelo A:

- Inserta la cita con `store.cite(id, selection:)` en la posición del cursor y coloca el cursor donde indica el valor devuelto, justo después del token. El foco vuelve al borrador.
- Para leer y fijar el cursor, envuelve un `NSTextView` en una vista de SwiftUI. Si prefiere la selección nativa de `TextEditor`, que exige subir la versión mínima de macOS, lo pide antes al integrador.
- Muestra cada fuente con su botón «Citar aquí».
- Cuando cambia `openRequest`, desplaza el panel hasta la fuente de `focusedSourceID` y la resalta.

Modelo B:

- Dibuja la demanda a partir de `store.draft.rendered()`: cada nota con su número, enlazada.
- Llama a `store.openSource(id)` al pulsar una nota o una fila de la cronología.
- Muestra los tokens `unknown` como texto marcado y sin enlace.
- No escribe en `store.text`. El estilo elegido y la posición de la cronología viven en el estado de la presentación, no en el borrador.
- Toma los tres hechos de la cronología de `DemoCase.chronology`.
- La llamada de nota va pegada a la palabra anterior: al dibujar, se descartan los espacios que haya justo antes de un token conocido. La versión web ya lo hace así.
- Cada versión envía al endpoint los estilos que ella ofrece, y el servidor elige uno de esa lista. La app ofrece `editorial`, `maximalista`, `clasico`, `arial` y `rejilla2026`. La versión web ofrece `editorial` y `clasico`.
- El PDF contiene solo la demanda: el argumento, la cronología y las notas con el título y la página de cada fuente, para que la referencia siga siendo útil en papel.

## Ramas y entregas

El punto de partida es la punta de `main` en el remoto al minuto 0. Las ramas de trabajo salen de ahí. Entre el minuto 0 y la primera entrega, el integrador solo publica en `main` cambios de este documento y de la versión web (`index.html` y `pruebas/`), nunca de `Sources/` ni de `Package.swift`.

### Arranque de cada agente

```bash
git clone https://github.com/Homerototis/drafty.git
cd drafty
git rev-parse origin/main
```

Modelo A:

```bash
git switch -c drafty/editor origin/main
```

Modelo B:

```bash
git switch -c drafty/presentacion origin/main
```

Modelo C:

```bash
git switch -c drafty/apoyo origin/main
```

Si varios agentes corren en el mismo equipo, cada uno trabaja en su propio clon o en su propia copia de trabajo, nunca en la misma carpeta. Desde el directorio del repositorio:

```bash
git worktree add -b drafty/editor ../drafty-editor main
git worktree add -b drafty/presentacion ../drafty-presentacion main
git worktree add -b drafty/apoyo ../drafty-apoyo main
```

### Entrega

Cada agente comprueba que compila, registra su cambio y publica su rama. Ejemplo para el Modelo A:

```bash
swift build && swift test
git add Sources/Drafty/Editor
git commit
git push -u origin drafty/editor
```

El mensaje del commit lleva los cuatro datos de la entrega:

```text
Editor: citar en el cursor y volver al fragmento

Qué funciona: …
Cómo comprobarlo: …
Bloqueo o cambio de contrato: ninguno | …
```

El cuarto dato es el propio commit. Si un agente solo puede responder por chat, recibe este documento y los archivos de su carpeta, y devuelve un diff para que el integrador lo aplique a su rama.

### Revisión

Cuando A o B publica una entrega, el Modelo C la abre sin crear rama propia sobre ella:

```bash
git fetch origin
git switch --detach origin/drafty/editor
```

Compila, abre la app y recorre los puntos del contrato que tocan a esa entrega y los pasos de la prueba final que ya se puedan dar. En el editor, la prioridad es el cursor: insertar al principio, en medio y al final del borrador, con texto seleccionado y con acentos o emojis antes del cursor, y comprobar que el foco vuelve al borrador y que los IDs de las fuentes siguen intactos.

Pasa al integrador un informe con cuatro datos: rama y commit revisados, qué comprobó, qué falla y cómo reproducirlo, y la corrección que propone. El Modelo C no corrige código ajeno por su cuenta. Si propone un cambio, lo manda como diff en el informe y lo aplica el dueño de la carpeta.

### Integración

El integrador revisa cada rama y las incorpora una por una desde `main`:

```bash
git fetch origin
git merge --no-ff origin/drafty/editor
swift build && swift test
git merge --no-ff origin/drafty/presentacion
swift build && swift test
git merge --no-ff origin/drafty/apoyo
git push origin main
```

El integrador trabaja en un entorno Linux: ahí corre las pruebas del núcleo, pero no puede compilar la interfaz SwiftUI. Por eso, después de cada `git push origin main`, el Modelo C trae `main` en la Mac, ejecuta `swift build` y `swift run Drafty`, y confirma al integrador que la app compila y abre. Hasta esa confirmación, la integración no se da por buena.

Como cada rama toca carpetas distintas, Git no debería marcar conflictos. Si marca uno, el integrador revisa ambos cambios, conserva las carpetas acordadas, completa el merge y prueba la ruta de cita antes de seguir. Después de cada integración, los agentes traen `main` a su rama con `git merge origin/main` antes de continuar. `main` es siempre la versión que se va a ensayar.

## Cronograma de 180 minutos

El minuto 0 es el momento en que Homero arranca las sesiones de los modelos A, B y C. La hora queda anotada en «Estado».

| Minutos | Modelo A | Modelo B | Modelo C | Integración |
| --- | --- | --- | --- | --- |
| 0–20 | Compila el esqueleto y decide cómo leer y fijar el cursor. | Compila el esqueleto y bosqueja la demanda en pantalla y en PDF. | Lee el contrato del endpoint y confirma con Homero el proveedor y la clave. | Confirma que todos parten del mismo commit de `main` y resuelve dudas del contrato. |
| 20–75 | Implementa redactar, citar y volver al fragmento. | Construye la vista de demanda y las notas enlazadas. | Implementa el endpoint y lo prueba con peticiones de ejemplo. | Recibe los commits de A y B y comprueba la cita de ida y vuelta. |
| 75–115 | Prueba el editor integrado y corrige fallos de cursor o enlaces. | Termina la cronología enlazada y la exportación a PDF. | Publica el endpoint antes del minuto 100. Revisa la entrega del editor. | Abre la primera versión completa, verifica el PDF y mide la memoria. |
| 115–145 | Revisa la trazabilidad entre la cronología y las fuentes. | Con un endpoint disponible al minuto 115, añade «Sugerir presentación». | Acompaña la conexión con el endpoint y revisa la entrega de presentación. | Integra y verifica la aprobación de la propuesta. Guarda un commit estable al minuto 145. |
| 145–180 | Prueba la demo desde cero. | Pule la legibilidad y el manejo de errores. | Recorre la prueba final completa desde un clon limpio y reporta lo que falle. | Ensaya el recorrido, vuelve a medir la memoria y consolida solo las correcciones que lo mejoren. |

## Propuesta de IA y corte del minuto 115

La llamada de IA recibe el texto del caso ficticio y los IDs de sus fuentes. Devuelve un estilo de entre los disponibles y el párrafo junto al cual insertar la cronología. El abogado revisa la propuesta y decide si la aplica. El borrador queda tal como lo escribió el usuario.

### Contrato del endpoint

El Modelo C construye el servidor y el Modelo B lo consume. Los dos trabajan en paralelo contra esta forma:

```text
POST http://localhost:8787/sugerir
Content-Type: application/json

Petición  → { text, sourceIds, styles, paragraphCount }
Respuesta → { style, chronologyAfterParagraph }
```

- En la app, la petición y la respuesta son `SuggestionRequest` y `SuggestionResponse`, de `DraftyCore`.
- `styles` es la lista de nombres de estilo que ofrece la presentación. El Modelo B decide cuáles son y los envía. `style` es uno de esa lista.
- `chronologyAfterParagraph` es un entero entre 0 y `paragraphCount − 1`.
- El servidor comprueba la salida del modelo antes de responder. Si no cumple lo anterior, responde con estado 502.
- El servidor responde con `Access-Control-Allow-Origin: *` y atiende la petición `OPTIONS` previa, porque la versión web lo llama desde el navegador.
- La presentación comprueba la respuesta con `SuggestionResponse.isValid(for:)` antes de aplicarla. Ante cualquier otro estado, una respuesta inválida o más de 10 segundos de espera, avisa al usuario y deja disponible «Insertar cronología».
- La dirección del endpoint vive en una sola constante dentro de `Sources/Drafty/Presentacion/`.
- En el minuto 20, el Modelo B comprueba que la app puede llamar a `http://localhost` cuando se abre con `swift run`. Si macOS lo bloquea, avisa al integrador de inmediato.

### Servidor

- Un solo archivo, `servidor/sugerir.js`, que arranca con `node servidor/sugerir.js`. Node 18 o superior, sin dependencias: usa el `fetch` nativo, sin SDK.
- **Proveedor de hoy: la API de Anthropic, en llamada directa.** La decisión se tomó en el minuto 95; la conexión por MCP queda para después de la demo y está descrita más abajo.
- La llamada al modelo vive en una sola función, separada del servidor HTTP, para poder cambiar de proveedor sin tocar el resto.
- Petición a `POST https://api.anthropic.com/v1/messages` con las cabeceras `content-type: application/json` y `anthropic-version: 2026-10-21`, más la credencial: `x-api-key` si existe `ANTHROPIC_API_KEY`, o `Authorization: Bearer` si existe `ANTHROPIC_AUTH_TOKEN`.
- Modelo en la variable `DRAFTY_MODEL`, con `claude-opus-5-5` por defecto. Se escribe tal cual, sin sufijo de fecha.
- Cuerpo: `max_tokens` de 1024 y `output_config: { effort: "low" }`. En este modelo el razonamiento no se puede apagar y consume parte de `max_tokens`, así que 128 se queda corto. No se envían `thinking`, `budget_tokens`, `temperature` ni un `tool_choice` forzado: devuelven error 400.
- El servidor lee el texto de la respuesta, lo interpreta como JSON y comprueba `style` y `chronologyAfterParagraph` contra la petición. Si `stop_reason` no es `end_turn`, si el JSON no se puede leer o si los valores no cumplen el contrato, responde 502.
- El servidor corta su propia llamada a los 9 segundos y responde 504, para no pasar de los 10 que espera la app.
- La clave nunca entra en la app, en `index.html` ni en el repositorio, ni se imprime en la consola.

### MCP, después de la demo

La idea de producto es que el usuario conecte su propio agente a Drafty por MCP, en lugar de que Drafty llame a un modelo con una clave. Drafty expondría un servidor MCP local con tres herramientas: leer el borrador, listar las fuentes y proponer una presentación. La propuesta llegaría a la misma pantalla de revisión que hoy, y el abogado la aplicaría o la descartaría igual. Así la app no guarda claves y cada usuario elige su modelo.

No entra hoy porque invierte el sentido de la conexión (el modelo llama a la app, no al revés) y eso toca las dos versiones de la interfaz a menos de una hora del corte. El contrato de `POST /sugerir` no cambia: la validación y la pantalla de revisión que se construyen hoy son las que reutilizará la vía MCP. El detalle de cómo encaja está en «Siguiente etapa: director editorial y motor de rejilla».

### Director editorial: `POST /plan`

```text
POST http://localhost:8787/plan
Content-Type: application/json

Petición  → { paragraphs, styles, formats, documents }
Respuesta → { version: 1, style, format, chronologyAfterParagraph,
              pullQuote: { paragraph, start, end, accentStart, accentEnd } | null,
              stats: [{ document, start, end, contextStart, contextEnd }],
              chart: { type: "bars", bars: [{ paragraph, amountStart, amountEnd, labelStart, labelEnd }] } | null,
              exhibitTitle }
```

- `paragraphs` son los párrafos del borrador, en orden. Los rangos de la respuesta se cuentan en unidades UTF-16 dentro del párrafo indicado.
- El modelo no devuelve posiciones: devuelve la frase que elige, y el servidor la busca en el párrafo. Si no aparece carácter por carácter, o si contiene un token `[[id]]`, esa cita se descarta y el plan sigue sin ella. Lo que no es literal nunca llega a la página.
- `documents` son los documentos fuente, con `id`, `title` y `text`. `stats` trae hasta tres cifras o plazos citados de ellos: el rango de la cifra y el de la frase que la contiene, dentro del texto del documento. Las que no aparecen tal cual se descartan. El agente no calcula plazos: solo cita.
- `chart` es una gráfica de barras para comparar cantidades del borrador: lo reclamado frente a lo que alega la contraparte, por ejemplo. Cada barra apunta a la cantidad y a su rótulo, los dos literales y del mismo párrafo. Hacen falta al menos dos barras válidas. La página convierte la cantidad escrita en número, dibuja las barras en proporción y, si son dos, calcula la diferencia y la rotula como calculada por Drafty. El agente no calcula nada. Si una cantidad cambia en el borrador, la gráfica se retira.
- Un estilo, un formato o un índice de párrafo fuera de lo permitido sí invalidan el plan entero, y el servidor responde 502.
- `accentStart` y `accentEnd` marcan las palabras que llevan color de acento; van dentro de la cita o son nulos.
- `exhibitTitle` es texto nuevo, de 110 caracteres como máximo. No se aplica solo: el usuario lo acepta marcando una casilla.
- La página vuelve a validar el plan (`validatePlan`) y la app lo hará con `LayoutPlan.isValid(for:styles:)`. Un plan inválido se rechaza entero.
- Un servidor que no conoce `/plan` responde 404 y la página usa `/sugerir`, que sigue igual para la app.

### Agente de documentos: `POST /procesar`

Cuando el usuario sube un documento, la versión web pide al servidor que lo lea y lo describa. Si el servidor no responde, la página se queda con un extracto calculado en el navegador.

```text
POST http://localhost:8787/procesar
Content-Type: application/json

Petición  → { title, text }
Respuesta → { summary, date }
```

- `text` llega recortado a 12 000 caracteres como máximo.
- `summary` es un resumen en español de una a tres frases y no más de 400 caracteres. Describe qué es el documento, quién lo emite y qué pide o establece. No añade nada que no esté en el texto.
- `date` es la fecha principal del documento tal como aparece escrita en él, o una cadena vacía si no la hay.
- Misma credencial, mismo modelo, mismo corte a los 9 segundos y mismas cabeceras para el navegador que `/sugerir`. Si la salida del modelo no cumple la forma, responde 502.

### Corte

El endpoint se publica en `drafty/apoyo` antes de las 20:45 UTC. Si a las 20:55 UTC no está integrado y probado contra la versión web, la demo va sin IA. La app para Mac solo lo conecta si la vista de demanda ya está terminada. El botón «Insertar cronología», con los tres hechos precargados, se construye en cualquier caso, porque es también la salida cuando la llamada falla.

## Encargos para pegar en cada sesión

### Modelo A

```text
Lee AGENTS.md y dime de qué commit partes con git rev-parse origin/main. Trabaja en la rama drafty/editor y solo dentro de Sources/Drafty/Editor. Comprueba primero que swift build y swift test pasan. Implementa el editor y el panel de fuentes según el contrato. Prueba la inserción en el cursor y que openSource lleva al fragmento correcto. Entrega un commit con el resumen de cuatro datos y publica la rama. Si necesitas cambiar la interfaz o algo fuera de tu carpeta, pasa la propuesta al integrador antes de aplicarla.
```

### Modelo B

```text
Eres el Modelo B (Presentación) de Drafty. Lee AGENTS.md completo. Trabaja en la rama drafty/presentacion, creada desde origin/main recién traído, y solo dentro de Sources/Drafty/Presentacion. Estás en una Mac: antes de tocar nada ejecuta swift build y swift test y dime si pasan. Si swift build falla en Sources/Drafty/Editor, pásame el error tal cual y no lo arregles. Implementa PresentationPane según el contrato, en este orden: (1) la demanda maquetada a partir de store.draft.rendered(), con cada nota como un número que se puede pulsar y llama a store.openSource; (2) la lista de notas con título y página; (3) el botón «Insertar cronología» con DemoCase.chronology, donde cada fila abre su fuente, y un selector del párrafo tras el que va; (4) los estilos clasico y moderno; (5) exportar a PDF solo la demanda. index.html es la implementación de referencia de esta misma vista en web: reproduce su comportamiento, no su código. Respeta la sección «Memoria». Deja «Sugerir presentación» para el final y solo si el endpoint ya existe. Compila con swift build después de cada paso. Entrega un commit con el resumen de cuatro datos y publícalo con git push -u origin drafty/presentacion.
```

### Modelo C

```text
Lee AGENTS.md y dime de qué commit partes con git rev-parse origin/main. Trabaja en la rama drafty/apoyo y solo dentro de servidor/. El proveedor es la API de Anthropic en llamada directa, como describe la sección «Servidor»; la clave la pongo yo en una variable de entorno y no debes pedírmela ni imprimirla. Implementa servidor/sugerir.js según el contrato del endpoint, pruébalo con peticiones de ejemplo y publica la rama antes de las 20:45 UTC con el resumen de cuatro datos. Cuando te avise de una entrega del editor o de la presentación, revísala como indica la sección «Revisión» y dame el informe. Cuando te avise de una integración en main, trae main, ejecuta swift build y swift run Drafty, y dime si compila y abre.
```

### Codex · diseño de la versión web

```text
Lee AGENTS.md, sobre todo «Situación actual», «Diseño editorial» y «Reglas de trabajo». Trae origin/main y crea la rama drafty/web-diseno desde ahí. Trabaja solo dentro del bloque que va de la línea ESTILOS:INICIO a la línea ESTILOS:FIN de index.html: no toques el marcado, los scripts ni ningún otro bloque <style>. No cambies nombres de clase ni de id; si te falta uno, pídemelo. Tres metas, en este orden. (1) La interfaz (cabecera, paneles, botones, campos, tarjetas de fuente, barra de la vista) con el sistema de diseño Carbon de IBM, escrito a mano con sus tokens: escala de espaciado 2-4-8-12-16-24-32-40-48, escala tipográfica, IBM Plex si está instalada y una fuente del sistema si no, temas claro y oscuro, foco visible de 2 px. Sin CDN, sin paquetes y sin descargar tipografías. (2) Los cinco estilos de documento (.sheet.style-editorial, .style-maximalista, .style-clasico, .style-arial y .style-rejilla2026) como sistemas de rejilla cerrados: cada uno fija su unidad base en --u (8, 6, 4, 4 y 8 px), y todos sus tamaños, interlineados, márgenes y separaciones son múltiplos de esa unidad, de modo que el texto caiga sobre la rejilla que se ve al marcar «Rejilla». Glosas al margen en editorial, maximalista y rejilla2026; sin glosas en clasico y arial. Columna de lectura de 62 caracteres como máximo, alineada a la izquierda. (3) La hoja como una página carta de 816 por 1056 px con sus márgenes, sobre un fondo gris, y la impresión limpia en @media print. Conserva la regla [hidden]. Si puedes, comprueba con node pruebas/web-demo.js; si no puedes ejecutarla, dilo en la entrega. Publica la rama con git push -u origin drafty/web-diseno antes de las 21:30 UTC, con el resumen de cuatro datos.
```

### Gemini · agente de documentos

```text
Lee AGENTS.md, sobre todo «Situación actual» y «Agente de documentos: POST /procesar». Trae origin/main a tu rama drafty/apoyo. Añade a servidor/sugerir.js la ruta POST /procesar con ese contrato, reutilizando la función que llama al modelo, la credencial, el corte a los 9 segundos y las cabeceras de /sugerir. Pruébala con tu servidor simulado y publica la rama antes de las 21:25 UTC con el resumen de cuatro datos. Después ayuda a Homero a arrancar el servidor con su credencial: «Sugerir infografía» dice que no hay conexión porque el servidor no está en marcha.
```

## Prueba final de la demo

Se recorre en la app para Mac. La versión web pasa los pasos 1 a 4, con la impresión del navegador como salida a PDF.

1. Escribe una frase en medio del borrador e inserta la cita del acuse al final de esa frase.
2. Abre la nota en la vista de demanda y verifica que enfoca el pasaje «Recibido el 9 de mayo».
3. Inserta la cronología y abre el acuse desde su fila. Si hay IA, prueba antes «Sugerir presentación» y aplica la propuesta.
4. Exporta a PDF y comprueba que aparecen el argumento, las notas con página y la cronología.
5. Anota la memoria que marca el Monitor de Actividad con la vista de demanda abierta.

## Siguiente etapa: director editorial y motor de rejilla

Homero decidió llevar a la demo lo que alcance de esta etapa. El corte es a las 22:30 UTC (16:30 en México); de ahí a las 23:00 UTC se graba el video.

Hecho, con pruebas:

- **`LayoutPlan` v1 y su validador**, en `DraftyCore`, en el servidor y en la versión web, con el mismo contrato.
- **Director editorial:** la ruta `POST /plan`. El modelo señala una frase literal y el servidor la convierte en rango; si no es literal, rechaza el plan.
- **Revisión y aplicación en la versión web:** el plan se muestra antes de aplicarse. Fija estilo, formato, posición de la cronología y cita destacada, que se dibuja con el texto del borrador y se retira sola si el párrafo cambia.
- **Texto propuesto aparte:** el título del cuadro que propone el agente solo entra si el usuario marca su casilla.
- **Cifras tomadas de las fuentes:** cada una se dibuja con su frase literal y un enlace a su documento.
- **Gráfica de barras:** el agente la propone cuando el borrador compara cantidades. Si no lo hace, Drafty las detecta por su cuenta, y coteja la diferencia calculada con el saldo que afirme el escrito. El caso «Demanda mercantil por honorarios» (`?caso=adeudo`), con partes y cantidades inventadas, sirve para probarla.
- **Formatos con páginas:** Carta, Oficio (216 × 340 mm) y Presentación 16:9. El documento se reparte en páginas del formato elegido y, si el contenido no cabe, se añaden páginas; en 16:9 son láminas. Cada página lleva su pie numerado. `?continuo=1` deja la hoja como una tira sin paginar.
- **Cuadro con línea de tiempo en SVG**, índice automático, cifras destacadas y espacio para imágenes.

Pendiente de esta etapa: el motor único de composición (la paginación de hoy la hace el navegador, bloque a bloque, y un bloque más alto que una página la alarga), los demás arquetipos, el campo `stats` en `DraftyCore`, la vía MCP y todo ello en la app para Mac.

### Meta

Drafty produce documentos con el nivel editorial del informe de referencia (rejilla de columnas, portadillas, citas destacadas en dos colores, cifras grandes y cuadros con título-tesis) y los exporta en tres formatos reales: Carta, Oficio y Presentación 16:9. El texto literal del abogado y la trazabilidad de las citas `[[id]]` no se tocan.

### Idea central

Un agente, el director editorial, lee el borrador y las fuentes y devuelve un `LayoutPlan`: un JSON que compone el documento con un conjunto cerrado de arquetipos de página y de bloque. Un motor determinista pagina y dibuja. El modelo decide; el código ejecuta. El modelo nunca escribe HTML, CSS ni PDF.

### Reglas del plan

- **El plan apunta, no copia.** Una cita destacada llega como «párrafo 3, caracteres 40 a 112», nunca como texto. El motor extrae el texto del borrador. Las palabras con color de acento también son rangos.
- **Las cifras son literales y verificables.** Un callout lleva el ID de su fuente y el rango dentro de ella. El validador comprueba que el número aparece tal cual. El agente no calcula plazos ni fechas: solo cita.
- **Decisiones y textos nuevos van por separado.** Elegir un arquetipo o una posición es maquetar y se aplica tras una revisión. Un título-tesis, un sumario o unos puntos clave son palabras que el abogado no escribió: llegan como propuestas que se aceptan una por una y, al aceptarse, pasan a formar parte del borrador.
- **El validador vive en `DraftyCore`**, junto al de `SuggestionResponse`. Un plan que no pasa se rechaza entero y se usa el plan por defecto.
- **El plan lleva número de versión.** La respuesta actual de `/sugerir`, `{ style, chronologyAfterParagraph }`, es su caso más simple.

### Arquetipos

Primera tanda, cuatro: portada, pliego narrativo con cita destacada y cifras, cuadro de línea de tiempo, y fuentes. Después: divisores de sección, apertura ejecutiva con puntos clave, pliego de impacto a dos mitades, síntesis argumental en columnas numeradas y cuadros comparativos o de barras. El arte de portadas y divisores es SVG paramétrico en la paleta del estilo, sin imágenes pesadas.

Las convenciones que hoy lee la versión web (`>` para una caja, `! cifra | texto`, `![imagen]` y los títulos con `#`) son un plan escrito a mano. Se conservan como la vía manual del mismo modelo de bloques.

### Formatos

| Formato | Medida | Rejilla |
| --- | --- | --- |
| Carta | 612 × 792 pt | Columna de lectura de unos 62 caracteres más columna de glosas y cifras; cuadros a ancho completo. |
| Oficio | Por confirmar | La misma anchura de columna que Carta; la altura extra se usa para cuadros probatorios largos y notas, sin partir tablas. |
| Presentación 16:9 | 960 × 540 pt | Rejilla de 4 o 12 columnas; cuadros en la mitad derecha; notas sobre un filete inferior. |

- La medida de Oficio está por confirmar: la propuesta usa el Legal estadounidense (612 × 1008 pt), y el oficio mexicano habitual es más corto, de 216 × 340 mm.
- La presentación no es un reflujo del escrito. Una lámina admite mucho menos texto, así que exige resumir, y resumir es generar texto. Va al final.

### Motor

Un solo motor de composición para la app y para la web, de modo que el mismo documento pagine igual en todas partes. Typst es el candidato: compila igual en cualquier equipo y justifica bien, que es lo que falló en SwiftUI. La vista previa es ese mismo PDF, generado al pulsar «Maquetar». Por verificar: cómo se interceptan en ese PDF los clics de las notas para volver a la fuente. La alternativa de dos motores (CoreText en la Mac y Paged.js en la web) queda descartada mientras no haga falta, porque paginarían distinto.

El revisor por visión, un segundo pase del modelo sobre las páginas ya dibujadas, queda fuera de la primera versión: viudas, huérfanas y tablas partidas se resuelven con reglas del motor.

### Encaje con lo que existe

- **`DraftyCore`:** el plan se compone sobre `Draft.rendered()`, por índice de párrafo y número de nota.
- **Versión web y app:** dejan de tener cada una su maquetación; las dos muestran el resultado del mismo motor.
- **MCP:** el `LayoutPlan` es lo que viaja. Drafty expone «leer borrador», «listar fuentes» y «proponer plan»; el agente del usuario propone, y Drafty valida y pide aprobación. `/sugerir` y MCP comparten contrato.
- **Privacidad:** el borrador y las fuentes viajan a un modelo externo. Antes de usarlo con asuntos de clientes hay que decidir proveedor y retención de datos. La vía MCP ayuda, porque cada usuario usa su propio agente.

### Fases

| Fase | Qué se hace | Por qué en ese orden |
| --- | --- | --- |
| 0 | Llevar a `DraftyCore` los bloques, los documentos con origen y fecha de consulta, y el guardado, con casos de prueba compartidos entre Swift y la web. | Es la deuda de la demo: hoy cada versión lee el borrador de forma distinta. |
| 1 | `LayoutPlan` v1 y su validador, alimentado a mano. | Fija el contrato antes de meter IA. |
| 2 | Motor único con Carta y Oficio paginados. | Entrega el PDF real, que es lo que el abogado presenta. |
| 3 | Director editorial: primero decisiones, después textos propuestos con aprobación. | El riesgo jurídico está aquí; conviene llegar con validador y motor ya probados. |
| 4 | Servidor MCP con el mismo contrato. | Reutiliza todo lo anterior. |
| 5 | Más cuadros, presentación 16:9, revisor por visión e ilustración generada. | Valor añadido, no base. |

## Estado

| Punto | Estado |
| --- | --- |
| Plataforma | Dos versiones: app nativa para Mac en SwiftUI, que es la principal, y versión web en `index.html`. |
| Núcleo `DraftyCore` | Hecho, con `LayoutPlan` v1 y su validador. 19 pruebas pasan con Swift 6.0 en Linux. |
| App SwiftUI | El esqueleto compila y abre la ventana en la Mac de Homero. |
| Versión web | Completa: documentos enteros que se procesan al subirlos y se citan desde un lector, algo de Markdown, cifras destacadas, espacio para imágenes, índice automático y ocho estilos (el de la casa, cinco de rejilla, uno de lectura accesible y uno definido por el usuario), con interfaz Carbon. Pasa `pruebas/web-demo.js` (166 comprobaciones). Incluye el director editorial, los tres formatos y la línea de tiempo. Falta probar el servidor con una credencial real. |
| Repositorio remoto | https://github.com/Homerototis/drafty |
| Minuto 0 | 11 de diciembre, 18:46 UTC. El minuto 115 cae a las 20:41 UTC y el 180 a las 21:46 UTC. |
| Editor | Entregado por Codex e integrado en `main` (`84597a6`). Compila en macOS junto con la presentación, según el informe de Gemini. Falta el recorrido manual de citar con el cursor. |
| Presentación | Entregada por Muse e integrada en `main` (`6559647`). Gemini la compiló y abrió en macOS. El justificado completo no funciona en SwiftUI y queda fuera de la demo. |
| Endpoint de IA | `POST /sugerir`, `POST /procesar` y `POST /plan`. Probados con la página contra un modelo simulado. Falta probarlos con una credencial real. |
| Memoria | Sin medir. El objetivo provisional de 100 MB no se afirma en la demo. |
| Licencia | MIT. |
| Demo integrada | Integrada en la versión web y cubierta por `pruebas/web-demo.js`. Recorrido fijado en `index.html?caso=cna`. El ensayo cronometrado y el video los hace Homero. |

## Registro de entregas

El integrador copia aquí cada entrega recibida.

| Commit | Agente | Qué funciona | Cómo comprobarlo | Bloqueo o cambio de contrato |
| --- | --- | --- | --- | --- |
| `f811c04` | Claude | Esqueleto web: las tres fuentes y la interfaz mínima `window.drafty`. | Abrir `index.html` y ejecutar `drafty.getDraft()` en la consola. | Ninguno. |
| «Base SwiftUI» | Claude | Núcleo con el contrato en código y sus pruebas. Esqueleto de la app con las tres columnas. | `swift test` y `swift run Drafty`. | Ninguno. Homero la compiló y abrió en su Mac. |
| «Versión web completa» | Claude | La demo entera en `index.html`: citar, volver al fragmento, cronología, estilos, propuesta de IA e impresión. | `node pruebas/web-demo.js`, o abrir `index.html` y seguir la prueba final. | La propuesta de IA solo se ha probado contra un endpoint simulado. |
| `84597a6` | Codex | Editor sobre `NSTextView`: cita en el cursor con `DraftyStore.cite`, foco de vuelta al borrador, deshacer, y panel de fuentes con «Citar aquí» y resaltado al abrir. | `swift run Drafty` en macOS: escribir con acentos y emoji, citar el acuse en distintos puntos y abrir su nota. | Escrito en Linux, sin compilar la interfaz. Pendiente de confirmación en la Mac. |
| `6559647` | Muse | Vista de demanda con cinco estilos, glosas laterales, indicador de calor por párrafo, maquetación a petición, cronología enlazada, propuesta de IA y PDF. | `swift run Drafty`: cambiar de estilo, insertar la cronología, abrir una nota y exportar el PDF. | El justificado completo no funciona en SwiftUI. Los nombres de estilo cambian. |
| `fbfde4f` | Gemini | `servidor/sugerir.js`: `POST /sugerir` sobre la API de Anthropic, con validación, CORS y corte a los 9 segundos. | Definir la credencial, `node servidor/sugerir.js` y pulsar «Sugerir presentación». | Ninguno. Solo probado contra un servidor simulado y sin credencial. |
| `993f590` | Codex | Diseño de la versión web: interfaz con los tokens de Carbon en tema claro y oscuro, cinco estilos de documento con su rejilla, hoja carta e impresión. | `node pruebas/web-demo.js` (98 comprobaciones), o abrir `index.html`, cambiar de estilo y marcar «Rejilla». | Ninguno. Solo cambió el bloque `ESTILOS`. |
| `d9a9108` | Gemini | Ruta `POST /procesar` en `servidor/sugerir.js`: resumen y fecha del documento, con la misma credencial, modelo, corte y cabeceras que `/sugerir`. | Arrancar el servidor con la credencial y añadir un documento en la versión web: la tarjeta pasa a decir «Resumen del agente». | Ninguno. Probado de punta a punta con la página contra un modelo simulado; falta una credencial real. |
| «Versión web: estilo de lectura accesible y menú Mi estilo» | Claude | Sexto estilo, de lectura accesible, y un menú para definir un estilo propio. | `node pruebas/web-demo.js` (166 comprobaciones). | Ninguno. |

## Cambios de contrato

| Commit | Cambio |
| --- | --- |
| «Reparto: Muse en presentación y Gemini de apoyo» | Muse asume el Modelo B. Gemini pasa a Modelo C, con la carpeta `servidor/` y la revisión de entregas. Se añade el contrato del endpoint de IA. |
| «Base SwiftUI» | La versión principal pasa a ser un paquete de Swift para Mac. En ella, `window.drafty` se convierte en `DraftyStore`, el evento `drafty:draftchange` desaparece porque SwiftUI observa `store.text`, y el reparto va por carpetas en lugar de bloques. El token, los IDs de las fuentes y el contrato del endpoint no cambian. Se añade la meta de memoria. |
| «Dos versiones» | Se conserva la versión web en `index.html`, a cargo del integrador. El endpoint vuelve a responder con cabeceras para el navegador. El Modelo C confirma en la Mac cada integración. |
| «Reparto: Antigravity en presentación» | Antigravity sustituye a Muse como Modelo B desde el minuto 75. Trabaja en la Mac y compila la interfaz antes de entregar. El contrato no cambia. |
| «Endpoint: API de Anthropic hoy, MCP después» | El servidor llama a la API de Anthropic sin SDK, con el modelo en `DRAFTY_MODEL`. El corte de IA pasa a las 20:55 UTC. La conexión por MCP queda descrita como siguiente paso. El contrato de `POST /sugerir` no cambia. |
| `6559647` | Nombres de estilo: sale `moderno` y entran `editorial`, `maximalista`, `arial` y `rejilla2026`; se mantiene `clasico`. Cada versión envía su propia lista. El justificado completo queda fuera de la demo. |
| «Versión web: diseño editorial y fuentes con origen» | Nueva sección «Diseño editorial». Las fuentes llevan origen y enlace. Un párrafo que empieza con `> ` es una caja de texto. En la versión web la cronología sale de las fuentes que traen fecha y hecho. `DraftyCore` todavía no cambia. |
