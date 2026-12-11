# Drafty · documento central de coordinación

Drafty es un editor jurídico con fuentes a la vista. En la demo, el abogado redacta, cita un fragmento de un acuse, vuelve a ese pasaje desde la cita y revisa una demanda maquetada con una cronología. Hay 180 minutos, tres agentes de código y una persona que decide.

Este archivo es la única fuente de verdad sobre el reparto, el contrato, el flujo de ramas y el estado. Codex lo carga por nombre. Claude y Gemini lo cargan a través de `CLAUDE.md` y `GEMINI.md`, que solo apuntan aquí. El `README.md` es la portada para quien evalúa el repositorio y no repite el contrato.

## Cómo usar este documento

- Léelo completo al empezar y otra vez cada vez que retomes el trabajo.
- Solo el integrador lo edita, y solo en `main`. Si necesitas un cambio, pídelo al integrador antes de aplicarlo en tu código.
- La versión vigente es siempre la de `main` en el remoto:

  ```bash
  git fetch origin
  git show origin/main:AGENTS.md
  ```

- Los cambios que afectan a más de un agente quedan anotados en «Cambios de contrato», al final, con el commit en el que entraron.

## Reparto

Los tres agentes trabajan sobre el mismo archivo, `index.html`, cada uno en su rama y dentro de sus bloques.

| Rol | Agente | Rama | Bloques de `index.html` | Entrega |
| --- | --- | --- | --- | --- |
| Integrador | Claude | `main` | Esqueleto, separadores, este documento | Fija el punto de partida, registra cambios de contrato, integra las dos ramas y prueba la demo completa. |
| Modelo A · Editor | Codex | `drafty/editor` | Marcado y script `EDITOR` | Borrador, panel con las tres fuentes ficticias, botón «Citar aquí» y retorno al fragmento citado. Conserva el cursor al pulsar el botón y los identificadores de las fuentes al editar. |
| Modelo B · Presentación | Gemini | `drafty/presentacion` | Marcado y script `PRESENTACION`, y el bloque `ESTILOS` (pantalla e impresión) | Vista de demanda, notas numeradas y enlazadas, cronología con referencias y salida por impresión a PDF. Incorpora la propuesta de IA si el endpoint está disponible dentro del plazo. |

Homero decide el alcance, arranca las sesiones de Codex y Gemini, y pasa los mensajes entre los tres.

## Reglas de trabajo

- La aplicación es un solo archivo, `index.html`, que se abre directamente en el navegador. No hay paso de compilación ni dependencias.
- No se cargan recursos de red (fuentes, librerías, imágenes remotas). La única llamada de red permitida es la del endpoint de IA, y la demo tiene que funcionar sin ella.
- Toda la interfaz está en español. Los datos del caso son ficticios.
- Cada agente toca solo el interior de sus bloques. Nadie mueve, borra ni renombra las líneas de marcador ni los separadores.
- Un cambio fuera de tus bloques, o un cambio de interfaz, se propone al integrador antes de escribirlo.

## Mapa de `index.html`

El archivo tiene cinco bloques, en este orden. Cada uno va entre una línea `…:INICIO` y una línea `…:FIN`.

| Orden | Marcador | Dueño | Contenido |
| --- | --- | --- | --- |
| 1 | `ESTILOS` | Modelo B | El único `<style>` del archivo: pantalla y `@media print`. |
| 2 | `EDITOR · marcado` | Modelo A | `#editor-pane` con `#draft`, y `#source-pane` con los fragmentos. |
| 3 | `PRESENTACION · marcado` | Modelo B | `#presentation-pane`. |
| 4 | `EDITOR · script` | Modelo A | Define `window.drafty` y emite `drafty:draftchange`. |
| 5 | `PRESENTACION · script` | Modelo B | Renderiza la vista a partir de `window.drafty`. |

Lo que queda fuera de los bloques (`<head>`, `<header>`, `<main id="app">`, separadores) es del integrador.

El commit base ya trae una versión mínima y funcional del script `EDITOR`: `getDraft()` y `openSource(id)` responden y el evento se emite al escribir. El Modelo B puede probar contra la interfaz real desde el primer minuto. El Modelo A sustituye esa versión por la completa.

## Contrato entre el editor y la presentación

### Interfaz

```text
window.drafty.getDraft()     → { text, sources }
sources                      → [{ id, title, page, excerpt }]
window.drafty.openSource(id) → muestra y enfoca el fragmento citado;
                               devuelve true si el ID existe y false si no
document                     ← evento drafty:draftchange al escribir o insertar una cita
Token en el borrador         → [[acuse-1]]
```

- `text` es el contenido de `#draft` tal como está, con sus tokens. `page` es un número.
- El evento no lleva datos. Quien lo recibe llama a `getDraft()`.
- Un token es `[[id]]`, donde `id` cumple `[a-z0-9-]+`. Expresión de referencia: `/\[\[([a-z0-9-]+)\]\]/g`.
- Los párrafos del borrador se separan con una línea en blanco y se numeran desde 0.

### Fuentes

Los tres identificadores son fijos. El Modelo A puede pulir títulos y extractos, pero no cambia los IDs ni la frase «Recibido el 9 de mayo», que la prueba final busca.

| ID | Título | Página | Hecho para la cronología |
| --- | --- | --- | --- |
| `oficio-1` | Oficio de requerimiento · anexo 1 | 1 | 6 de mayo. La autoridad requiere acreditar la personalidad en tres días hábiles. |
| `acuse-1` | Acuse de recepción · anexo 2 | 1 | 9 de mayo. Se presenta la respuesta al requerimiento. |
| `resolucion-1` | Resolución · anexo 3 | 2 | 12 de mayo. La autoridad tiene por no presentada la respuesta. |

### Lo que hace cada lado

Modelo A:

- Inserta el token en la posición del cursor de `#draft` y deja el cursor justo después del token. El foco vuelve al borrador.
- Emite `drafty:draftchange` tanto al escribir como al insertar una cita. Asignar `textarea.value` desde código no dispara `input`, así que la inserción emite el evento por su cuenta.
- Mantiene cada fragmento como un elemento `.source` cuyo `id` es el ID de la fuente, dentro de `#source-pane`.
- En `openSource(id)` desplaza el panel hasta el fragmento, le da el foco y le pone la clase `is-focused`, que retira de los demás.

Modelo B:

- Renderiza cada token como una nota numerada según el orden de primera aparición en el texto. Si un ID se repite, reutiliza su número.
- Llama a `openSource(id)` al pulsar una nota o una fila de la cronología.
- Valida cada ID contra `sources` antes de enlazar. Un token con ID desconocido se muestra como texto marcado y sin enlace.
- No modifica `#draft` ni `#source-pane`. El estilo elegido y la posición de la cronología viven en el estado de la presentación, no en el texto del borrador.
- Guarda los tres hechos de la cronología como datos dentro del script `PRESENTACION`, cada uno con el ID de su fuente.
- En la vista imprimible incluye el título y la página de cada nota, para que la referencia siga siendo útil en el PDF. Al imprimir se oculta todo salvo la demanda.

### Nombres reservados

- IDs de elementos del Modelo A: `editor-pane`, `draft`, `source-pane`, los tres IDs de las fuentes y cualquier otro con prefijo `ed-`.
- IDs de elementos del Modelo B: `presentation-pane` y cualquier otro con prefijo `pres-`.
- Clases que A pone y B estiliza: `source`, `source-title`, `source-excerpt`, `is-focused`. Si A añade otra clase que necesite estilo, la avisa en su entrega.

### Dato de prueba

Forma exacta de lo que devuelve `getDraft()`, por si hace falta aislar la presentación:

```json
{
  "text": "El 9 de mayo se presentó la respuesta al requerimiento. [[acuse-1]]",
  "sources": [
    {
      "id": "acuse-1",
      "title": "Acuse de recepción · anexo 2",
      "page": 1,
      "excerpt": "Recibido el 9 de mayo. Respuesta al requerimiento."
    }
  ]
}
```

## Ramas y entregas

El punto de partida es la punta de `main` en el remoto al minuto 0. Las dos ramas de trabajo salen de ahí. Entre el minuto 0 y la primera entrega, el integrador solo publica en `main` cambios de este documento, nunca de `index.html`.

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

Si los dos agentes corren en el mismo equipo, el integrador puede abrir dos copias de trabajo desde el directorio del repositorio en lugar de dos clones:

```bash
git worktree add -b drafty/editor ../drafty-editor main
git worktree add -b drafty/presentacion ../drafty-presentacion main
```

### Entrega

Cada agente prepara su cambio, lo registra y publica su rama. Ejemplo para el Modelo A:

```bash
git add index.html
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

El cuarto dato es el propio commit. Si un agente solo puede responder por chat, recibe este documento y el `index.html` del commit base, y devuelve un diff de sus bloques para que el integrador lo aplique a su rama.

### Integración

El integrador revisa cada rama y las incorpora una por una desde `main`:

```bash
git fetch origin
git merge --no-ff origin/drafty/editor
git diff --check HEAD^ HEAD
git merge --no-ff origin/drafty/presentacion
git diff --check HEAD^ HEAD
git push origin main
```

Si Git marca un conflicto, el integrador revisa ambos cambios, conserva los bloques acordados, completa el merge y prueba la ruta de cita antes de seguir. Después de cada integración, los agentes traen `main` a su rama con `git merge origin/main` antes de continuar. `main` es siempre la versión que se va a ensayar.

## Cronograma de 180 minutos

El minuto 0 es el momento en que Homero arranca las sesiones de los modelos A y B. La hora queda anotada en «Estado».

| Minutos | Modelo A | Modelo B | Integración |
| --- | --- | --- | --- |
| 0–20 | Revisa el texto y las tres fuentes del esqueleto y los ajusta. | Bosqueja la pantalla y la vista impresa. | Confirma que ambos parten del mismo commit de `main` y resuelve dudas del contrato. |
| 20–75 | Implementa redactar, citar y volver al fragmento. | Construye la vista de demanda y las notas contra la interfaz del esqueleto. | Recibe ambos commits y comprueba la cita de ida y vuelta. |
| 75–115 | Prueba el editor integrado y corrige fallos de cursor o enlaces. | Termina la cronología enlazada y la impresión a PDF. | Abre la primera versión completa y verifica el PDF. |
| 115–145 | Revisa la trazabilidad entre la cronología y las fuentes. | Con un endpoint disponible al minuto 115, añade «Sugerir presentación». | Integra y verifica la aprobación de la propuesta. Guarda un commit estable al minuto 145. |
| 145–180 | Prueba la demo desde cero. | Pule la legibilidad y el manejo de errores. | Ensaya el recorrido y consolida solo las correcciones que lo mejoren. |

## Propuesta de IA y corte del minuto 115

La llamada de IA recibe el texto del caso ficticio y los IDs de sus fuentes. Devuelve un estilo de entre los disponibles y el párrafo junto al cual insertar la cronología. El abogado revisa la propuesta y decide si la aplica. La vista valida el estilo y el número de párrafo antes de aplicarlos, y mantiene el borrador tal como lo escribió el usuario. La clave vive en el servidor y nunca entra en `index.html` ni en el repositorio.

Forma prevista de la respuesta, a confirmar cuando exista el endpoint:

```json
{ "style": "clasico", "chronologyAfterParagraph": 1 }
```

Si al minuto 115 no hay endpoint, queda un botón «Insertar cronología» con los tres hechos precargados y la plantilla de impresión. Ese botón se construye en cualquier caso, porque es también la salida cuando la llamada falla.

## Encargos para pegar en cada sesión

### Modelo A

```text
Lee AGENTS.md y dime de qué commit partes con git rev-parse origin/main. Trabaja en la rama drafty/editor. Implementa los bloques EDITOR de index.html según el contrato. Prueba la inserción en el cursor y que openSource abre el fragmento correcto. Entrega un commit con el resumen de cuatro datos y publica la rama. Si necesitas cambiar la interfaz, pasa la propuesta al integrador antes de aplicarla.
```

### Modelo B

```text
Lee AGENTS.md y dime de qué commit partes con git rev-parse origin/main. Trabaja en la rama drafty/presentacion. Implementa los bloques PRESENTACION y ESTILOS de index.html según el contrato. Prueba contra la interfaz que ya trae el esqueleto y repite la prueba con la vista integrada cuando esté disponible. Prioriza la nota enlazada, la cronología y el PDF. Aplica el corte de IA del minuto 115. Entrega un commit con el resumen de cuatro datos y publica la rama.
```

## Prueba final de la demo

1. Escribe una frase en medio del borrador e inserta la cita del acuse al final de esa frase.
2. Abre la nota en la vista de demanda y verifica que enfoca el pasaje «Recibido el 9 de mayo».
3. Inserta la cronología y abre el acuse desde su fila. Si hay IA, prueba antes «Sugerir presentación» y aplica la propuesta.
4. Imprime a PDF y comprueba que aparecen el argumento, las notas con página y la cronología.

## Estado

| Punto | Estado |
| --- | --- |
| Commit base | `f811c04` trae el esqueleto. Las ramas salen de la punta de `main` al minuto 0. |
| Repositorio remoto | https://github.com/Homerototis/drafty, con `main` publicada. |
| Minuto 0 | Pendiente. |
| Contrato | Versión inicial de este documento. |
| Editor | Versión mínima en el esqueleto. Pendiente de implementar. |
| Presentación | Pendiente de implementar. |
| Endpoint de IA | Sin decidir. |
| Demo integrada | Pendiente de implementar y ensayar. |

## Registro de entregas

El integrador copia aquí cada entrega recibida.

| Commit | Agente | Qué funciona | Cómo comprobarlo | Bloqueo o cambio de contrato |
| --- | --- | --- | --- | --- |
| `f811c04` | Claude | Esqueleto con los cinco bloques, tres fuentes y versión mínima de `window.drafty`. | Abrir `index.html`, escribir en el borrador y ejecutar `drafty.getDraft()` y `drafty.openSource('acuse-1')` en la consola. | Ninguno. |

## Cambios de contrato

Ninguno desde la versión inicial.
