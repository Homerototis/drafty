#!/usr/bin/env node
/**
 * Drafty · servidor/typst-motor.js
 *
 * Motor determinista de composición editorial hacia Typst (.typ -> PDF).
 * Consume el mismo contrato LayoutPlan v1 de DraftyCore, servidor/sugerir.js e index.html:
 *   - Formatos: carta (215.9 × 279.4 mm), oficio mexicano (216 × 340 mm) y presentacion 16:9 (338.67 × 190.5 mm).
 *   - El plan apunta por rangos UTF-16: nunca copia texto del borrador ni calcula cifras en el modelo.
 *   - exhibitTitle solo se aplica cuando acceptExhibitTitle === true.
 */

"use strict";

const { execFile } = require("node:child_process");
const fs = require("node:fs");
const os = require("node:os");
const path = require("node:path");

const FORMATOS_PAGINA = {
  carta: { width: "215.9mm", height: "279.4mm", marginX: "20mm", marginY: "22mm" },
  oficio: { width: "216mm", height: "340mm", marginX: "20mm", marginY: "22mm" },
  presentacion: { width: "338.67mm", height: "190.5mm", marginX: "18mm", marginY: "15mm" },
};

const PALETAS_ESTILO = {
  casa: { acento: "#0538ad", secundario: "#0a8fe0", fondo: "#ffffff", glosa: "#eef4ff", serif: true },
  editorial: { acento: "#73291f", secundario: "#b8472e", fondo: "#fffdf7", glosa: "#f7f0e6", serif: true },
  maximalista: { acento: "#eb520a", secundario: "#d91f7a", fondo: "#ffffff", glosa: "#ffebd1", serif: false },
  clasico: { acento: "#111111", secundario: "#444444", fondo: "#ffffff", glosa: "#f5f5f5", serif: true },
  arial: { acento: "#111111", secundario: "#444444", fondo: "#ffffff", glosa: "#f5f5f5", serif: false },
  rejilla2026: { acento: "#0d7380", secundario: "#059ea6", fondo: "#faf7f0", glosa: "#edf2ed", serif: false },
  accesible: { acento: "#144085", secundario: "#144085", fondo: "#fcf9ed", glosa: "#f2ede0", serif: false },
};

/**
 * Escapa texto arbitrario para insertarlo como contenido literal seguro en Typst.
 */
function escaparTypst(texto) {
  return String(texto || "")
    .replace(/\\/g, "\\\\")
    .replace(/#/g, "\\#")
    .replace(/\*/g, "\\*")
    .replace(/_/g, "\\_")
    .replace(/\[/g, "\\[")
    .replace(/\]/g, "\\]")
    .replace(/\$/g, "\\$")
    .replace(/</g, "\\<")
    .replace(/>/g, "\\>")
    .replace(/@/g, "\\@")
    .replace(/~/g, "\\~")
    .replace(/`/g, "\\`");
}

function dividirParrafos(texto) {
  return String(texto || "")
    .replace(/\r\n/g, "\n")
    .split(/\n\s*\n/)
    .map((p) => p.trim())
    .filter((p) => p.length > 0);
}

/**
 * Numera tokens [[id]] por orden de primera aparición, igual que Draft.rendered() en DraftyCore.
 */
function renderizarCitas(parrafos, sources) {
  const fuenteMap = new Map((sources || []).map((s) => [s.id, s]));
  const numeroPorId = new Map();
  const notas = [];

  const parrafosSegmentados = parrafos.map((parrafo) => {
    const segmentos = [];
    const regex = /\[\[([a-z0-9-]+)\]\]/g;
    let cursor = 0;
    let match;

    while ((match = regex.exec(parrafo)) !== null) {
      let previo = parrafo.slice(cursor, match.index);
      const id = match[1];
      const fuente = fuenteMap.get(id);

      if (fuente) {
        previo = previo.replace(/[ \t\n]+$/, "");
        if (previo) segmentos.push({ type: "text", text: previo });
        let num = numeroPorId.get(id);
        if (!num) {
          num = notas.length + 1;
          numeroPorId.set(id, num);
          notas.push({ number: num, source: fuente });
        }
        segmentos.push({ type: "note", number: num, sourceId: id });
      } else {
        if (previo) segmentos.push({ type: "text", text: previo });
        segmentos.push({ type: "unknown", token: match[0] });
      }
      cursor = match.index + match[0].length;
    }

    const resto = parrafo.slice(cursor);
    if (resto) segmentos.push({ type: "text", text: resto });
    return segmentos;
  });

  return { parrafosSegmentados, notas };
}

function parsearMonto(texto) {
  const match = /(\d{1,3}(?:[, ]\d{3})+|\d+)(?:\.(\d+))?/.exec(texto || "");
  if (!match) return null;
  let valor = parseFloat(match[1].replace(/[, ]/g, "") + (match[2] ? "." + match[2] : ""));
  if (/mill[oó]n/i.test(texto)) valor *= 1000000;
  else if (/\bmil\b/i.test(texto)) valor *= 1000;
  return Number.isFinite(valor) && valor > 0 ? valor : null;
}

function segmentosATypst(segmentos, paleta, estilo) {
  return segmentos
    .map((seg) => {
      if (seg.type === "text") {
        return escaparTypst(seg.text);
      }
      if (seg.type === "note") {
        if (estilo === "accesible") {
          return `#text(fill: rgb("${paleta.acento}"), weight: "bold")[ \\[${seg.number}\\]]`;
        }
        return `#super(text(fill: rgb("${paleta.acento}"), weight: "bold")[${seg.number}])`;
      }
      return `#text(fill: rgb("#c91c1c"), weight: "bold")[${escaparTypst(seg.token)}]`;
    })
    .join("");
}

/**
 * Genera un documento Typst (.typ) completo a partir del borrador, las fuentes y un LayoutPlan v1.
 */
function generarDocumentoTypst({
  title = "Escrito de demanda",
  subtitle = "Caso ficticio para demostración",
  section = "Hechos",
  draftText = "",
  paragraphs = null,
  sources = [],
  documents = [],
  chronology = [],
  plan = null,
  acceptExhibitTitle = false,
}) {
  const listaParrafos = Array.isArray(paragraphs) ? paragraphs : dividirParrafos(draftText);
  const estilo = plan && PALETAS_ESTILO[plan.style] ? plan.style : "casa";
  const formatoKey = plan && FORMATOS_PAGINA[plan.format] ? plan.format : "carta";
  const formato = FORMATOS_PAGINA[formatoKey];
  const paleta = PALETAS_ESTILO[estilo];
  const esApaisado = formatoKey === "presentacion";

  const { parrafosSegmentados, notas } = renderizarCitas(listaParrafos, sources);

  const fontDecl =
    estilo === "arial"
      ? '("Arial", "Helvetica Neue", "Liberation Sans")'
      : estilo === "accesible"
        ? '("Verdana", "Helvetica Neue", "Liberation Sans")'
        : paleta.serif
          ? '("Georgia", "Times New Roman", "Linux Libertine")'
          : '("Helvetica Neue", "IBM Plex Sans", "Liberation Sans")';

  const bodySize = estilo === "accesible" ? "13pt" : "10.5pt";
  const leading = estilo === "accesible" ? "1.0em" : "0.68em";

  // Resolver cita destacada literal desde los rangos UTF-16 del párrafo
  let pullQuoteTypst = "";
  let pullQuoteParrafo = -1;
  if (plan && plan.pullQuote && Number.isInteger(plan.pullQuote.paragraph)) {
    const pq = plan.pullQuote;
    const pTexto = listaParrafos[pq.paragraph];
    if (
      typeof pTexto === "string" &&
      Number.isInteger(pq.start) &&
      Number.isInteger(pq.end) &&
      pq.start >= 0 &&
      pq.end <= pTexto.length &&
      pq.end - pq.start >= 20
    ) {
      const cita = pTexto.slice(pq.start, pq.end);
      if (!cita.includes("[[") && !cita.includes("]]")) {
        pullQuoteParrafo = pq.paragraph;
        let interior;
        if (
          Number.isInteger(pq.accentStart) &&
          Number.isInteger(pq.accentEnd) &&
          pq.accentStart >= pq.start &&
          pq.accentEnd <= pq.end &&
          pq.accentEnd > pq.accentStart
        ) {
          const pre = escaparTypst(pTexto.slice(pq.start, pq.accentStart));
          const acc = escaparTypst(pTexto.slice(pq.accentStart, pq.accentEnd));
          const suf = escaparTypst(pTexto.slice(pq.accentEnd, pq.end));
          interior = `${pre}#text(fill: rgb("${paleta.secundario}"))[${acc}]${suf}`;
        } else {
          interior = escaparTypst(cita);
        }
        pullQuoteTypst = `#block(
  width: 100%,
  inset: (left: 10pt, y: 8pt, right: 8pt),
  fill: rgb("${paleta.glosa}"),
  stroke: (left: 3pt + rgb("${paleta.acento}")),
)[#text(size: 15pt, weight: "bold", fill: rgb("${paleta.acento}"))[«${interior}»]]`;
      }
    }
  }

  // Resolver cifras literales tomadas de los documentos fuente (stats)
  const docsLookup = new Map(
    (documents.length ? documents : sources.map((s) => ({ id: s.id, title: s.title, text: s.excerpt || "" }))).map(
      (d) => [d.id, d]
    )
  );
  const statsBlocks = [];
  if (plan && Array.isArray(plan.stats)) {
    for (const st of plan.stats.slice(0, 3)) {
      const doc = docsLookup.get(st.document);
      if (!doc || typeof doc.text !== "string") continue;
      if (
        Number.isInteger(st.start) &&
        Number.isInteger(st.end) &&
        Number.isInteger(st.contextStart) &&
        Number.isInteger(st.contextEnd) &&
        st.contextStart >= 0 &&
        st.contextEnd <= doc.text.length &&
        st.start >= st.contextStart &&
        st.end <= st.contextEnd &&
        st.end > st.start
      ) {
        const cifra = escaparTypst(doc.text.slice(st.start, st.end).trim());
        const contexto = escaparTypst(doc.text.slice(st.contextStart, st.contextEnd).trim());
        statsBlocks.push(`#block(width: 100%, stroke: (top: 2pt + rgb("${paleta.acento}")), inset: (top: 6pt))[
  #text(size: 20pt, weight: "bold", fill: rgb("${paleta.acento}"))[${cifra}] \\
  #text(size: 8.5pt, fill: rgb("#444444"))[«${contexto}»] \\
  #text(size: 8pt, weight: "bold")[${escaparTypst(doc.title)}]
]`);
      }
    }
  }

  const statsTypst = statsBlocks.length
    ? `#grid(columns: (${statsBlocks.map(() => "1fr").join(", ")}), gutter: 12pt, ${statsBlocks.map((b) => `[${b}]`).join(", ")})`
    : "";

  // Resolver gráfica comparativa de barras (chart)
  let chartTypst = "";
  if (plan && plan.chart && plan.chart.type === "bars" && Array.isArray(plan.chart.bars)) {
    const barras = [];
    for (const b of plan.chart.bars.slice(0, 4)) {
      const pTexto = listaParrafos[b.paragraph];
      if (typeof pTexto !== "string") continue;
      if (
        b.amountStart >= 0 &&
        b.amountEnd <= pTexto.length &&
        b.amountEnd > b.amountStart &&
        b.labelStart >= 0 &&
        b.labelEnd <= pTexto.length &&
        b.labelEnd > b.labelStart
      ) {
        const cant = pTexto.slice(b.amountStart, b.amountEnd);
        const rot = pTexto.slice(b.labelStart, b.labelEnd);
        const valor = parsearMonto(cant);
        if (valor !== null && !rot.includes("[[") && !rot.includes("]]")) {
          barras.push({ cant, rot, valor });
        }
      }
    }
    if (barras.length >= 2) {
      const maxVal = Math.max(...barras.map((x) => x.valor), 1);
      const diffLine =
        barras.length === 2
          ? `#text(size: 9pt, weight: "bold", fill: rgb("${paleta.acento}"))[Diferencia (calculada por Drafty): ${escaparTypst(Math.abs(barras[0].valor - barras[1].valor).toLocaleString("es-MX"))}]\n`
          : "";
      const filasBarra = barras
        .map((b, idx) => {
          const pct = Math.max(Math.round((b.valor / maxVal) * 100), 3);
          const color = idx % 2 === 0 ? paleta.acento : paleta.secundario;
          return `#block(below: 6pt)[
  #grid(columns: (1fr, auto), [#text(size: 9pt, weight: "semibold")[${escaparTypst(b.rot)}]], [#text(size: 10pt, weight: "bold")[${escaparTypst(b.cant)}]])
  #rect(width: ${pct}%, height: 8pt, fill: rgb("${color}"), radius: 1.5pt)
]`;
        })
        .join("\n");
      chartTypst = `#block(width: 100%, inset: (y: 6pt), stroke: (top: 1pt + rgb("${paleta.acento}"), bottom: 0.6pt + rgb("#cccccc")))[
  #text(size: 8.5pt, weight: "bold", fill: rgb("${paleta.acento}"))[CUADRO COMPARATIVO] \\
  #text(size: 11pt, weight: "bold")[Comparación de cantidades citadas en el borrador] \\
  ${diffLine}
  ${filasBarra}
]`;
    }
  }

  // Cuadro de cronología
  const tituloCuadro =
    acceptExhibitTitle && plan && typeof plan.exhibitTitle === "string" && plan.exhibitTitle.trim()
      ? plan.exhibitTitle.trim()
      : "Cronología de hechos";
  const tieneCronologia =
    (plan && Number.isInteger(plan.chronologyAfterParagraph)) || chronology.length > 0;
  const indiceCrono =
    plan && Number.isInteger(plan.chronologyAfterParagraph)
      ? Math.min(Math.max(plan.chronologyAfterParagraph, 0), Math.max(listaParrafos.length - 1, 0))
      : null;

  let cronologiaTypst = "";
  if (tieneCronologia && chronology.length > 0) {
    const filasTabla = chronology
      .map(
        (h) =>
          `[${escaparTypst(h.date)}], [${escaparTypst(h.summary)}], [${escaparTypst(h.sourceTitle || h.sourceID || "")}]`
      )
      .join(",\n    ");
    cronologiaTypst = `#block(width: 100%, breakable: false, inset: (y: 6pt))[
  #text(size: 8.5pt, weight: "bold", fill: rgb("${paleta.acento}"))[CUADRO 1] \\
  #text(size: 11.5pt, weight: "bold")[${escaparTypst(tituloCuadro)}]
  #v(4pt)
  #table(
    columns: (auto, 1fr, auto),
    stroke: (x, y) => (top: if y == 0 { 1pt + rgb("${paleta.acento}") } else { 0.4pt + rgb("#cccccc") }, bottom: 0.6pt + rgb("#cccccc")),
    inset: (x: 6pt, y: 5pt),
    [*Fecha*], [*Hecho*], [*Fuente*],
    ${filasTabla}
  )
]`;
  }

  // Cuerpo de párrafos
  const bloquesArgumento = [];
  parrafosSegmentados.forEach((segs, idx) => {
    const crudo = listaParrafos[idx] || "";
    if (crudo.startsWith("> ")) {
      const segsCaja = segs.map((s, sIdx) =>
        sIdx === 0 && s.type === "text" ? { ...s, text: s.text.replace(/^>\s*/, "") } : s
      );
      bloquesArgumento.push(
        `#block(width: 100%, fill: rgb("${paleta.glosa}"), inset: 10pt, stroke: (left: 2.5pt + rgb("${paleta.acento}")))[${segmentosATypst(segsCaja, paleta, estilo)}]`
      );
    } else {
      bloquesArgumento.push(`#par[${segmentosATypst(segs, paleta, estilo)}]`);
    }

    if (!esApaisado && pullQuoteParrafo === idx && pullQuoteTypst) {
      bloquesArgumento.push(pullQuoteTypst);
    }
    if (!esApaisado && indiceCrono === idx && cronologiaTypst) {
      bloquesArgumento.push(cronologiaTypst);
    }
  });

  if (!esApaisado && indiceCrono === null && cronologiaTypst) {
    bloquesArgumento.push(cronologiaTypst);
  }
  if (!esApaisado && chartTypst) {
    bloquesArgumento.push(chartTypst);
  }

  // Notas al final
  const notasTypst = notas.length
    ? `#v(8pt)
#line(length: 100%, stroke: 0.6pt + rgb("#bbbbbb"))
#text(size: 9.5pt, weight: "bold", fill: rgb("${paleta.acento}"))[FUENTES CITADAS]
#v(3pt)
${notas
  .map(
    (n) =>
      `#block(below: 4pt)[#text(size: 8.8pt)[*${n.number}.* ${escaparTypst(n.source.title)}, p. ${escaparTypst(String(n.source.page ?? 1))}. _«${escaparTypst(n.source.excerpt || "")}»_]]`
  )
  .join("\n")}`
    : "";

  // Arte de portada geométrica en estilo casa
  const portadaBanner =
    estilo === "casa"
      ? `#block(width: 100%, height: ${esApaisado ? "44mm" : "28mm"}, fill: rgb("${paleta.acento}"), inset: 12pt, radius: 2pt)[
  #place(top + right, dx: -10pt, dy: -6pt, circle(radius: 22pt, fill: rgb("#db4fa0")))
  #place(bottom + right, dx: -44pt, dy: 4pt, circle(radius: 16pt, fill: rgb("#0dbdc2")))
  #align(bottom + left)[#text(fill: white, size: 9pt, weight: "bold")[DRAFTY · INFORME JURÍDICO]]
]`
      : "";

  const encabezado = `${portadaBanner}
#text(size: 22pt, weight: "bold", fill: rgb("${paleta.acento}"))[${escaparTypst(title)}] \\
#text(size: 9.5pt, fill: rgb("#555555"))[${escaparTypst(subtitle)}]
#v(4pt)
#line(length: 100%, stroke: 1.8pt + rgb("${paleta.acento}"))
#v(6pt)`;

  let cuerpoPrincipal;
  if (esApaisado) {
    const panelDerecho = [statsTypst, pullQuoteTypst, cronologiaTypst, chartTypst]
      .filter(Boolean)
      .join("\n#v(8pt)\n");
    if (panelDerecho) {
      cuerpoPrincipal = `#grid(
  columns: (1.15fr, 0.95fr),
  gutter: 14mm,
  [
    #text(size: 9.5pt, weight: "bold", fill: rgb("${paleta.acento}"))[${escaparTypst(section.toUpperCase())}]
    #v(4pt)
    ${bloquesArgumento.join("\n#v(6pt)\n")}
    ${notasTypst}
  ],
  [
    ${panelDerecho}
  ]
)`;
    } else {
      cuerpoPrincipal = `#columns(2, gutter: 10mm)[
  #text(size: 9.5pt, weight: "bold", fill: rgb("${paleta.acento}"))[${escaparTypst(section.toUpperCase())}]
  #v(4pt)
  ${bloquesArgumento.join("\n#v(6pt)\n")}
  ${notasTypst}
]`;
    }
  } else {
    cuerpoPrincipal = `${statsTypst ? statsTypst + "\n#v(10pt)\n" : ""}#text(size: 9.5pt, weight: "bold", fill: rgb("${paleta.acento}"))[${escaparTypst(section.toUpperCase())}]
#v(4pt)
${bloquesArgumento.join("\n#v(7pt)\n")}
${notasTypst}`;
  }

  return `#set page(
  width: ${formato.width},
  height: ${formato.height},
  margin: (x: ${formato.marginX}, y: ${formato.marginY}),
  fill: rgb("${paleta.fondo}"),
  footer: context [
    #line(length: 100%, stroke: 0.5pt + rgb("#cccccc"))
    #v(2pt)
    #grid(
      columns: (1fr, auto),
      [#text(size: 8pt, fill: rgb("#666666"))[Drafty · ${escaparTypst(title)}]],
      [#text(size: 8pt, fill: rgb("#666666"))[#counter(page).display("1 / 1", both: true)]]
    )
  ]
)
#set text(font: ${fontDecl}, size: ${bodySize}, lang: "es")
#set par(justify: false, leading: ${leading})

${encabezado}
${cuerpoPrincipal}
`;
}

/**
 * Compila un documento .typ a PDF usando el binario `typst` si está instalado.
 */
function compilarTypstAPdf(codigoTypst, { typstBin = process.env.TYPST_BIN || "typst" } = {}) {
  return new Promise((resolve, reject) => {
    const tmpDir = fs.mkdtempSync(path.join(os.tmpdir(), "drafty-typst-"));
    const inFile = path.join(tmpDir, "documento.typ");
    const outFile = path.join(tmpDir, "documento.pdf");
    fs.writeFileSync(inFile, codigoTypst, "utf8");

    execFile(typstBin, ["compile", inFile, outFile], { timeout: 9000 }, (err, _stdout, stderr) => {
      try {
        if (err) {
          const error = new Error(
            err.code === "ENOENT"
              ? "El binario 'typst' no está instalado en este sistema."
              : `Error al compilar Typst: ${String(stderr || err.message).trim()}`
          );
          error.code = err.code === "ENOENT" ? "TYPST_NOT_INSTALLED" : "TYPST_COMPILE_ERROR";
          reject(error);
          return;
        }
        const pdfBuffer = fs.readFileSync(outFile);
        resolve(pdfBuffer);
      } finally {
        fs.rmSync(tmpDir, { recursive: true, force: true });
      }
    });
  });
}

module.exports = {
  FORMATOS_PAGINA,
  PALETAS_ESTILO,
  escaparTypst,
  generarDocumentoTypst,
  compilarTypstAPdf,
};
