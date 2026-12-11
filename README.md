# Drafty

Drafty es una aplicación para elaborar documentos en la que la maquetación se delega a un sistema de diseño. Esta primera versión es un editor jurídico con fuentes a la vista. El abogado redacta su escrito junto a los documentos del expediente, cita un fragmento con un clic y puede volver desde cada cita al pasaje exacto que la respalda. El resultado se revisa como una demanda maquetada, con notas numeradas y una cronología de hechos, y se imprime a PDF.

Es un proyecto de hackatón, construido en 180 minutos. El caso de la demo y sus tres documentos son ficticios.

## Cómo abrirlo

La aplicación es un solo archivo sin dependencias ni compilación. Clona el repositorio y abre `index.html` en un navegador.

## Recorrido de la demo

1. Escribe una frase en medio del borrador e inserta la cita del acuse al final de esa frase.
2. Abre la nota en la vista de demanda y comprueba que enfoca el pasaje «Recibido el 9 de mayo».
3. Inserta la cronología y abre el acuse desde su fila.
4. Imprime a PDF y comprueba que aparecen el argumento, las notas con página y la cronología.

## Estado

El repositorio está en su commit base. Contiene el esqueleto de la página, las tres fuentes y la interfaz mínima entre el editor y la presentación. Citar desde el panel, la vista de demanda, la cronología y la impresión están pendientes de implementar. El recorrido de arriba describe el objetivo y todavía no se puede completar.

## Cómo se construye

Cuatro modelos de código trabajan en el proyecto, cada uno en su rama, con una persona que decide el alcance. Tres escriben en bloques separados del mismo archivo y el cuarto se ocupa del servidor de IA y de revisar las entregas.

| Rol | Agente | Rama |
| --- | --- | --- |
| Integrador | Claude | `main` |
| Editor | Codex | `drafty/editor` |
| Presentación | Muse | `drafty/presentacion` |
| Apoyo | Gemini | `drafty/apoyo` |

El reparto, el contrato entre los bloques, el flujo de ramas y el registro de entregas están en [`AGENTS.md`](AGENTS.md), que es el documento central de coordinación. `CLAUDE.md` y `GEMINI.md` solo remiten a él.

## Licencia

[MIT](LICENSE).
