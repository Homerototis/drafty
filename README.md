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

La demo se hace en la versión web, abierta desde el disco. No necesita red. La dirección es siempre la misma:

```text
index.html?caso=cna
```

Carga el caso de un club ficticio que responde un requerimiento de información, con el borrador escrito y sin fuentes.

1. **Añadir el documento.** «Añadir documento», origen «Mi computadora», archivo `ejemplos/requerimiento-simulado.docx`, «Procesar documento». La tarjeta muestra sus páginas, su fecha y un resumen.
2. **Citar.** Coloca el cursor al final del párrafo PRIMERO del borrador. En la tarjeta, «Abrir y citar»; selecciona un pasaje en el lector y pulsa «Citar selección». La cita cae en el cursor y la vista de la derecha se actualiza sola.
3. **Volver al pasaje.** En la vista, pulsa el número de la nota o su glosa: el panel de fuentes va al pasaje citado y lo resalta.
4. **Cronología.** «Insertar cronología» añade el cuadro con su línea de tiempo.
5. **Estilo y formato.** Cambia el estilo («De la casa», «Lectura accesible», «Mi estilo») y el formato («Carta», «Oficio», «Presentación 16:9»). El contenido se reparte en páginas.
6. **Director editorial.** Solo con el servidor de IA en marcha: «Sugerir infografía», revisar el plan y «Aplicar».
7. **PDF.** «Guardar como PDF».

Para ver la gráfica de barras hay un segundo caso, `index.html?caso=adeudo`, con cantidades inventadas. También necesita el servidor de IA.

Para trabajar con un escrito propio está `index.html?caso=libre`: abre en blanco, sin fuentes y sin leyendas de caso ficticio. Los títulos del escrito, marcados con `##` o escritos en mayúsculas en un renglón aparte, forman el índice. La página no guarda nada de lo que se pega.

La app para Mac queda como respaldo y no forma parte del recorrido. Compila y abre con `swift run Drafty`, trabaja con el caso del oficio y el acuse, y en ella hay que pulsar «Maquetar» después de citar para que la demanda se actualice.

### Lo que la demo no afirma

- **Justificado completo en la app para Mac.** El selector existe, pero SwiftUI no justifica el texto.
- **Consumo de memoria.** Ser ligera es una meta de la app, pero la cifra no se ha medido.
- **Paginación de imprenta.** Las páginas las reparte el navegador bloque a bloque; un bloque más alto que una página la alarga.

## Estado

- **Versión web:** permite recorrer la demo completa.
  - Se sube el documento entero, desde la computadora (Word o texto), desde internet o desde Google Drive. La página calcula sus páginas, encuentra su fecha y muestra un resumen.
  - Se cita seleccionando el pasaje en un lector. Cada cita guarda el fragmento literal, el origen, el enlace y la fecha de consulta.
  - Ocho estilos de documento: el de la casa, cinco construidos sobre una rejilla, uno de lectura accesible y uno que el usuario define desde un menú.
  - Tres formatos de página: Carta, Oficio y Presentación 16:9.
  - Índice automático, cita destacada, cifras grandes, espacio para imágenes y un cuadro de cronología con línea de tiempo.
  - Encabezado del escrito: juzgado al que se dirige, juicio, expediente y partes.
  - Glosas automáticas con los artículos, criterios y cláusulas que cada párrafo invoca; cronología armada con las fechas que narra el escrito; y notas pendientes resaltadas.
  - Una sección «Pruebas» que lista todas las fuentes al final, con los párrafos que las citan; se edita quitando las que no se ofrecen.
  - Documentos PDF: se adjuntan, se abren en el lector y se citan indicando el pasaje y la página.
  - El borrador admite algo de Markdown.
- **Inteligencia artificial:** un servidor local opcional conecta con un modelo. Lee cada documento y devuelve su resumen y su fecha. Como director editorial, propone un plan de maquetación que el usuario revisa antes de aplicar: estilo, formato, una cita destacada, cifras tomadas de las fuentes y, si el escrito compara cantidades, una gráfica de barras. Sin servidor, la página avisa y todo lo demás funciona.
- **App para Mac:** editor con cita en el cursor, vista de demanda con cinco estilos, glosas, cronología y exportación a PDF. Compila y abre en macOS. Trabaja con las tres fuentes del caso de ejemplo y todavía no tiene las novedades de la versión web.

Dos pruebas automáticas acompañan al código: las del núcleo (`swift test`, 19 pruebas) y la que recorre la versión web en un navegador sin ventana (166 comprobaciones). Esta última necesita Node y Playwright:

```bash
node pruebas/web-demo.js
```

Lo que no está probado: la ruta que resume documentos con una credencial real, y el recorrido manual completo en la app para Mac. El director editorial sí respondió con una credencial real durante la preparación.

### Servidor de IA

Necesita Node 18 o superior y una credencial de la API de Anthropic en una variable de entorno. La clave nunca entra en la página ni en el repositorio.

```bash
export ANTHROPIC_API_KEY
```

```bash
node servidor/sugerir.js
```

## Cómo está hecho

- **Nativo y ligero.** La app para Mac usa SwiftUI con los controles del sistema, sin vistas web ni librerías de terceros. El consumo de memoria es una meta del producto y se mide en cada versión estable.
- **El contrato es código.** `DraftyCore` solo usa Foundation y define el modelo, el token de cita y la numeración de notas. La interfaz de la app no repite esa lógica, y la versión web sigue las mismas reglas.
- **El borrador no se toca.** Las citas viajan como tokens `[[id]]` dentro del texto. La maquetación, la cronología y el estilo se calculan aparte.
- **El modelo decide y el código dibuja.** La IA no genera el documento: devuelve un plan de maquetación con decisiones y con rangos que apuntan al texto. Un validador rechaza cualquier plan que no cuadre con el borrador, y un motor determinista lo dibuja. Si el modelo propone texto nuevo, como el título de un cuadro, el usuario lo acepta de forma expresa.

## Cómo se construye

Cuatro modelos de código trabajan en el proyecto, cada uno en su rama y en sus carpetas, con una persona que decide el alcance. El integrador construye además la versión web.

| Rol | Agente | Rama |
| --- | --- | --- |
| Integrador | Claude | `main` |
| Editor | Codex | `drafty/editor` |
| Presentación | Antigravity | `drafty/presentacion` |
| Apoyo | Gemini | `drafty/apoyo` |

El reparto, el contrato, el flujo de ramas y el registro de entregas están en [`AGENTS.md`](AGENTS.md), que es el documento central de coordinación. `CLAUDE.md` y `GEMINI.md` solo remiten a él.

## Licencia

[MIT](LICENSE).
