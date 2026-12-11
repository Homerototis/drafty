#!/usr/bin/env node
/**
 * Drafty · servidor/sugerir.js
 *
 * Servidor local de IA para Drafty:
 *   - POST /sugerir   Propuesta de estilo y posición de cronología («Sugerir infografía»).
 *   - POST /procesar  Agente de documentos (resumen breve y fecha principal al cargar una fuente).
 *
 * Proveedor: API de Anthropic en llamada directa (POST /v1/messages), sin SDK ni dependencias.
 * Requisitos: Node 18 o superior (usa http y fetch nativos).
 *
 * Variables de entorno:
 *   - ANTHROPIC_API_KEY    Clave de API de Anthropic (se envía en la cabecera x-api-key).
 *   - ANTHROPIC_AUTH_TOKEN Token alternativo si no se define ANTHROPIC_API_KEY
 *                          (se envía en Authorization: Bearer <token>).
 *   - DRAFTY_MODEL         Modelo a consultar (por defecto: claude-opus-5-5).
 *   - PORT                 Puerto de escucha local (por defecto: 8787).
 *
 * Arranque:
 *   node servidor/sugerir.js
 *
 * Contratos:
 *   POST http://localhost:8787/sugerir
 *   Petición  -> { text, sourceIds, styles, paragraphCount }
 *   Respuesta -> { style, chronologyAfterParagraph }
 *
 *   POST http://localhost:8787/procesar
 *   Petición  -> { title, text }
 *   Respuesta -> { summary, date }
 */

"use strict";

const http = require("node:http");

const PORT = Number(process.env.PORT || 8787);
const DEFAULT_MODEL = "claude-opus-5-5";
const ANTHROPIC_VERSION = "2026-10-21";
const ANTHROPIC_MESSAGES_URL =
  process.env.ANTHROPIC_MESSAGES_URL || "https://api.anthropic.com/v1/messages";
const UPSTREAM_TIMEOUT_MS = 9000;
const MAX_BODY_BYTES = 1024 * 1024; // 1 MB
const MAX_DOCUMENT_CHARS = 12000;
const MAX_SUMMARY_CHARS = 400;

const CORS_HEADERS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Access-Control-Allow-Headers": "Content-Type",
};

class UpstreamError extends Error {
  constructor(message, statusCode = 502) {
    super(message);
    this.name = "UpstreamError";
    this.statusCode = statusCode;
  }
}

/**
 * Valida el cuerpo recibido en POST /sugerir.
 * Devuelve null si es válido, o un mensaje de error si no cumple el contrato.
 */
function validarPeticion(body) {
  if (!body || typeof body !== "object" || Array.isArray(body)) {
    return "El cuerpo debe ser un objeto JSON.";
  }
  if (typeof body.text !== "string") {
    return "El campo 'text' debe ser una cadena.";
  }
  if (!Array.isArray(body.sourceIds) || !body.sourceIds.every((id) => typeof id === "string")) {
    return "El campo 'sourceIds' debe ser un arreglo de cadenas.";
  }
  if (
    !Array.isArray(body.styles) ||
    body.styles.length === 0 ||
    !body.styles.every((s) => typeof s === "string" && s.length > 0)
  ) {
    return "El campo 'styles' debe ser un arreglo no vacío de cadenas.";
  }
  if (
    typeof body.paragraphCount !== "number" ||
    !Number.isInteger(body.paragraphCount) ||
    body.paragraphCount < 1
  ) {
    return "El campo 'paragraphCount' debe ser un entero mayor o igual a 1.";
  }
  return null;
}

/**
 * Valida el cuerpo recibido en POST /procesar.
 * Devuelve null si es válido, o un mensaje de error si no cumple el contrato.
 */
function validarPeticionProcesar(body) {
  if (!body || typeof body !== "object" || Array.isArray(body)) {
    return "El cuerpo debe ser un objeto JSON.";
  }
  if (typeof body.title !== "string") {
    return "El campo 'title' debe ser una cadena.";
  }
  if (typeof body.text !== "string" || body.text.trim().length === 0) {
    return "El campo 'text' debe ser una cadena no vacía.";
  }
  return null;
}

/**
 * Valida la respuesta del modelo para POST /sugerir contra la petición original.
 * Equivale a SuggestionResponse.isValid(for:) en DraftyCore.
 */
function esRespuestaValida(respuesta, peticion) {
  if (!respuesta || typeof respuesta !== "object" || Array.isArray(respuesta)) {
    return false;
  }
  const { style, chronologyAfterParagraph } = respuesta;
  if (typeof style !== "string" || !peticion.styles.includes(style)) {
    return false;
  }
  if (
    typeof chronologyAfterParagraph !== "number" ||
    !Number.isInteger(chronologyAfterParagraph) ||
    chronologyAfterParagraph < 0 ||
    chronologyAfterParagraph >= peticion.paragraphCount
  ) {
    return false;
  }
  return true;
}

/**
 * Valida la respuesta del modelo para POST /procesar.
 * summary: cadena en español no vacía y <= 400 caracteres.
 * date: cadena (puede ser vacía si no hay fecha en el documento).
 */
function esProcesamientoValido(respuesta) {
  if (!respuesta || typeof respuesta !== "object" || Array.isArray(respuesta)) {
    return false;
  }
  if (typeof respuesta.summary !== "string") {
    return false;
  }
  const summary = respuesta.summary.trim();
  if (summary.length === 0 || summary.length > MAX_SUMMARY_CHARS) {
    return false;
  }
  if (typeof respuesta.date !== "string") {
    return false;
  }
  const date = respuesta.date.trim();
  if (date.length > 160 || /[\r\n]/.test(date)) {
    return false;
  }
  return true;
}

/**
 * Interpreta el texto devuelto por el modelo como JSON.
 * Acepta JSON puro o envuelto en un bloque de código Markdown simple.
 */
function parsearJsonModelo(texto) {
  const limpio = texto.trim();
  try {
    return JSON.parse(limpio);
  } catch {
    const match = limpio.match(/^```(?:json)?\s*([\s\S]*?)\s*```$/i);
    if (!match) {
      return null;
    }
    try {
      return JSON.parse(match[1].trim());
    } catch {
      return null;
    }
  }
}

/**
 * Construye las cabeceras de autenticación para Anthropic sin exponer credenciales.
 */
function obtenerCabeceraCredencial() {
  const apiKey = process.env.ANTHROPIC_API_KEY;
  if (apiKey && apiKey.trim().length > 0) {
    return { "x-api-key": apiKey.trim() };
  }
  const authToken = process.env.ANTHROPIC_AUTH_TOKEN;
  if (authToken && authToken.trim().length > 0) {
    return { Authorization: `Bearer ${authToken.trim()}` };
  }
  return null;
}

/**
 * Única función de llamada al proveedor de IA (Anthropic Messages API).
 * Separada del servidor HTTP y compartida por /sugerir y /procesar.
 */
async function llamarModelo({ system, user }) {
  const authHeader = obtenerCabeceraCredencial();
  if (!authHeader) {
    throw new UpstreamError(
      "Falta credencial: define ANTHROPIC_API_KEY o ANTHROPIC_AUTH_TOKEN.",
      502
    );
  }

  const model = (process.env.DRAFTY_MODEL || DEFAULT_MODEL).trim();

  const payload = {
    model,
    max_tokens: 1024,
    output_config: { effort: "low" },
    system,
    messages: [{ role: "user", content: user }],
  };

  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), UPSTREAM_TIMEOUT_MS);

  let response;
  try {
    response = await fetch(ANTHROPIC_MESSAGES_URL, {
      method: "POST",
      headers: {
        "content-type": "application/json",
        "anthropic-version": ANTHROPIC_VERSION,
        ...authHeader,
      },
      body: JSON.stringify(payload),
      signal: controller.signal,
    });
  } catch (err) {
    if (err && err.name === "AbortError") {
      throw new UpstreamError("Tiempo de espera agotado al consultar el modelo.", 504);
    }
    throw new UpstreamError("No se pudo conectar con la API de Anthropic.", 502);
  } finally {
    clearTimeout(timer);
  }

  if (!response.ok) {
    throw new UpstreamError(`La API de Anthropic respondió con estado ${response.status}.`, 502);
  }

  let data;
  try {
    data = await response.json();
  } catch {
    throw new UpstreamError("Respuesta no JSON de la API de Anthropic.", 502);
  }

  if (data.stop_reason !== "end_turn") {
    throw new UpstreamError(`stop_reason inesperado: ${String(data.stop_reason)}.`, 502);
  }

  const texto = Array.isArray(data.content)
    ? data.content
        .filter((bloque) => bloque && bloque.type === "text" && typeof bloque.text === "string")
        .map((bloque) => bloque.text)
        .join("\n")
    : "";

  if (!texto.trim()) {
    throw new UpstreamError("El modelo no devolvió contenido de texto.", 502);
  }

  return texto;
}

/**
 * Propuesta de presentación/infografía para POST /sugerir.
 */
async function sugerirPresentacion(peticion) {
  const maxParagraphIndex = peticion.paragraphCount - 1;

  const systemPrompt = [
    "Eres un asistente de maquetación jurídica para Drafty.",
    "Debes elegir un estilo de presentación de la lista disponible y el índice del párrafo tras el cual conviene insertar la cronología de hechos.",
    "Responde únicamente con un objeto JSON válido, sin explicaciones ni texto adicional, con exactamente estas dos claves:",
    '{"style": "<uno de los estilos permitidos>", "chronologyAfterParagraph": <entero entre 0 y paragraphCount - 1>}',
  ].join("\n");

  const userPrompt = [
    `Estilos disponibles: ${JSON.stringify(peticion.styles)}`,
    `IDs de fuentes citables: ${JSON.stringify(peticion.sourceIds)}`,
    `Número de párrafos (indexados de 0 a ${maxParagraphIndex}): ${peticion.paragraphCount}`,
    "",
    "Texto del borrador:",
    peticion.text,
  ].join("\n");

  const texto = await llamarModelo({ system: systemPrompt, user: userPrompt });
  const sugerencia = parsearJsonModelo(texto);
  if (!esRespuestaValida(sugerencia, peticion)) {
    throw new UpstreamError("La salida del modelo no cumple el contrato de sugerencia.", 502);
  }

  return {
    style: sugerencia.style,
    chronologyAfterParagraph: sugerencia.chronologyAfterParagraph,
  };
}

/**
 * Agente de documentos para POST /procesar.
 * Extrae resumen (1 a 3 frases, <= 400 caracteres) y fecha principal literal del texto.
 */
async function procesarDocumento(peticion) {
  const titulo = peticion.title.trim() || "(sin título)";
  const textoRecortado = peticion.text.slice(0, MAX_DOCUMENT_CHARS);

  const systemPrompt = [
    "Eres un asistente documental jurídico para Drafty.",
    "Lee el documento y descríbelo ciñéndote estrictamente a lo que dice el texto, sin añadir nada que no esté en él.",
    "Responde únicamente con un objeto JSON válido, sin explicaciones ni texto adicional, con exactamente estas dos claves:",
    '{"summary": "<resumen en español>", "date": "<fecha principal o cadena vacía>"}',
    "Reglas:",
    "- 'summary': resumen en español de una a tres frases y no más de 360 caracteres (máximo absoluto 400). Describe qué es el documento, quién lo emite y qué pide o establece.",
    '- \'date\': la fecha principal del documento tal como aparece escrita en él, o "" si no hay ninguna.',
  ].join("\n");

  const userPrompt = [
    `Título del documento: ${titulo}`,
    "",
    "Texto del documento:",
    textoRecortado,
  ].join("\n");

  const texto = await llamarModelo({ system: systemPrompt, user: userPrompt });
  const resultado = parsearJsonModelo(texto);
  if (!esProcesamientoValido(resultado)) {
    throw new UpstreamError("La salida del modelo no cumple el contrato de procesamiento.", 502);
  }

  return {
    summary: resultado.summary.trim(),
    date: resultado.date.trim(),
  };
}

/**
 * Director editorial para POST /plan.
 * Devuelve un plan de maquetación (LayoutPlan v1) que apunta al texto por
 * rangos: el modelo señala una frase literal y aquí se convierte en posiciones.
 * Si la frase no aparece tal cual en el párrafo, el plan se rechaza.
 */
function validarPeticionPlan(body) {
  if (!body || typeof body !== "object") return "El cuerpo debe ser un objeto JSON.";
  if (!Array.isArray(body.paragraphs) || body.paragraphs.length === 0 || !body.paragraphs.every((p) => typeof p === "string")) {
    return "El campo 'paragraphs' debe ser una lista no vacía de cadenas.";
  }
  for (const campo of ["styles", "formats"]) {
    if (!Array.isArray(body[campo]) || body[campo].length === 0 || !body[campo].every((v) => typeof v === "string")) {
      return `El campo '${campo}' debe ser una lista no vacía de cadenas.`;
    }
  }
  if (body.documents !== undefined) {
    const validos = Array.isArray(body.documents) && body.documents.every(
      (d) => d && typeof d.id === "string" && typeof d.title === "string" && typeof d.text === "string"
    );
    if (!validos) return "El campo 'documents' debe ser una lista de { id, title, text }.";
  }
  return null;
}

function construirPlan(salida, peticion) {
  if (!salida || typeof salida !== "object") return null;
  const total = peticion.paragraphs.length;
  if (!peticion.styles.includes(salida.style) || !peticion.formats.includes(salida.format)) return null;
  if (!Number.isInteger(salida.chronologyAfterParagraph) || salida.chronologyAfterParagraph < 0 || salida.chronologyAfterParagraph >= total) return null;

  let pullQuote = null;
  const pq = salida.pullQuote;
  // Una cita que no es literal nunca llega a la página: se descarta esa pieza
  // y el resto del plan sigue siendo útil.
  if (
    pq && typeof pq === "object" &&
    Number.isInteger(pq.paragraph) && pq.paragraph >= 0 && pq.paragraph < total &&
    typeof pq.quote === "string" && pq.quote.trim().length >= 20 && pq.quote.length <= 320 &&
    !pq.quote.includes("[[") && !pq.quote.includes("]]")
  ) {
    const start = peticion.paragraphs[pq.paragraph].indexOf(pq.quote);
    if (start !== -1) {
      pullQuote = { paragraph: pq.paragraph, start, end: start + pq.quote.length, accentStart: null, accentEnd: null };
      if (typeof pq.accent === "string" && pq.accent.trim()) {
        const inside = pq.quote.indexOf(pq.accent);
        if (inside !== -1) {
          pullQuote.accentStart = start + inside;
          pullQuote.accentEnd = start + inside + pq.accent.length;
        }
      }
    }
  }

  // Cifras tomadas de las fuentes: cada una con su documento y sus rangos.
  // Solo pasan las que aparecen carácter por carácter en el documento.
  const stats = [];
  const documentos = Array.isArray(peticion.documents) ? peticion.documents : [];
  if (Array.isArray(salida.stats)) {
    for (const item of salida.stats.slice(0, 3)) {
      if (!item || typeof item.document !== "string" || typeof item.figure !== "string" || typeof item.context !== "string") continue;
      const doc = documentos.find((d) => d.id === item.document);
      if (!doc || !item.figure.trim() || item.figure.length > 24 || item.context.length > 180) continue;
      const contextStart = doc.text.indexOf(item.context);
      const inside = item.context.indexOf(item.figure);
      if (contextStart === -1 || inside === -1) continue;
      stats.push({
        document: doc.id,
        start: contextStart + inside,
        end: contextStart + inside + item.figure.length,
        contextStart,
        contextEnd: contextStart + item.context.length,
      });
    }
  }

  // Gráfica de barras: cada barra apunta a una cantidad y a su rótulo, los dos
  // literales y del mismo párrafo. Con menos de dos barras válidas no hay gráfica.
  let chart = null;
  if (salida.chart && Array.isArray(salida.chart.bars)) {
    const bars = [];
    for (const bar of salida.chart.bars.slice(0, 4)) {
      if (!bar || !Number.isInteger(bar.paragraph) || bar.paragraph < 0 || bar.paragraph >= total) continue;
      if (typeof bar.amount !== "string" || typeof bar.label !== "string") continue;
      if (!/\d/.test(bar.amount) || bar.amount.length > 40 || !bar.label.trim() || bar.label.length > 70) continue;
      if (bar.label.includes("[[") || bar.label.includes("]]")) continue;
      const texto = peticion.paragraphs[bar.paragraph];
      const amountStart = texto.indexOf(bar.amount);
      const labelStart = texto.indexOf(bar.label);
      if (amountStart === -1 || labelStart === -1) continue;
      bars.push({
        paragraph: bar.paragraph,
        amountStart,
        amountEnd: amountStart + bar.amount.length,
        labelStart,
        labelEnd: labelStart + bar.label.length,
      });
    }
    if (bars.length >= 2) chart = { type: "bars", bars };
  }

  let exhibitTitle = "";
  if (typeof salida.exhibitTitle === "string") {
    exhibitTitle = salida.exhibitTitle.trim();
    if (exhibitTitle.length > 110) return null;
  }

  return {
    version: 1,
    style: salida.style,
    format: salida.format,
    chronologyAfterParagraph: salida.chronologyAfterParagraph,
    pullQuote,
    stats,
    chart,
    exhibitTitle,
  };
}

async function dirigirMaquetacion(peticion) {
  const systemPrompt = [
    "Eres el director editorial de Drafty, un editor jurídico. Decides cómo maquetar un escrito; nunca lo reescribes.",
    "Responde únicamente con un objeto JSON válido, sin explicaciones, con exactamente estas claves:",
    '{"style": "<uno de los estilos>", "format": "<uno de los formatos>", "chronologyAfterParagraph": <índice de párrafo>, "pullQuote": {"paragraph": <índice>, "quote": "<frase copiada literalmente del párrafo>", "accent": "<de 2 a 4 palabras seguidas de esa frase>"}, "stats": [{"document": "<id del documento>", "figure": "<cifra o plazo copiado literalmente>", "context": "<frase del documento que contiene esa cifra, copiada literalmente>"}], "chart": {"bars": [{"paragraph": <índice>, "amount": "<cantidad copiada literalmente>", "label": "<de 2 a 6 palabras seguidas del mismo párrafo>"}]}, "exhibitTitle": "<título de hasta 100 caracteres>"}',
    "Reglas:",
    "- 'quote' debe ser una frase que aparezca carácter por carácter en el párrafo indicado, de 40 a 220 caracteres, sin corchetes dobles. Elige la que mejor resuma la posición del escrito.",
    "- No tomes 'quote' de un párrafo que empiece por '>', '!' o '#': esos ya van destacados.",
    "- 'accent' son de 2 a 4 palabras consecutivas tomadas de 'quote'.",
    "- 'stats' son hasta 3 cifras, plazos o fechas clave tomados de los documentos fuente. 'figure' tiene 24 caracteres como máximo y 'context' 160; los dos se copian carácter por carácter del documento, y 'figure' aparece dentro de 'context'. No calcules nada: solo cita. Si no hay documentos, devuelve una lista vacía.",
    "- 'chart': si el borrador compara dos o más cantidades de dinero (por ejemplo, lo que se reclama frente a lo que la contraparte alega que se le debe, o un saldo), propón una gráfica de barras de 2 a 4 barras. En cada barra, 'amount' es la cantidad tal como aparece escrita en el párrafo (por ejemplo \"$1,250,000.00\") y 'label' son de 2 a 6 palabras seguidas de ese mismo párrafo que digan qué es esa cantidad. No calcules ni redondees. Si no hay cantidades comparables, usa null.",
    "- 'exhibitTitle' es un título para el cuadro de cronología que enuncie lo que la cronología muestra. Es una propuesta: el abogado decidirá si la acepta. No afirmes hechos que no estén en el texto.",
    "- 'chronologyAfterParagraph' es el párrafo tras el cual conviene poner la cronología.",
  ].join("\n");

  const userPrompt = [
    `Estilos disponibles: ${JSON.stringify(peticion.styles)}`,
    `Formatos disponibles: ${JSON.stringify(peticion.formats)}`,
    "",
    "Párrafos del borrador, con su índice:",
    ...peticion.paragraphs.map((p, i) => `[${i}] ${p}`),
    "",
    "Documentos fuente:",
    ...(Array.isArray(peticion.documents) && peticion.documents.length
      ? peticion.documents.map((d) => `--- id: ${d.id} · ${d.title} ---\n${d.text}`)
      : ["(ninguno)"]),
  ].join("\n");

  const texto = await llamarModelo({ system: systemPrompt, user: userPrompt });
  const plan = construirPlan(parsearJsonModelo(texto), peticion);
  if (!plan) {
    throw new UpstreamError("La salida del modelo no cumple el contrato del plan de maquetación.", 502);
  }
  return plan;
}

function enviarJson(res, statusCode, body) {
  const payload = JSON.stringify(body);
  res.writeHead(statusCode, {
    ...CORS_HEADERS,
    "Content-Type": "application/json; charset=utf-8",
    "Content-Length": Buffer.byteLength(payload),
  });
  res.end(payload);
}

function leerCuerpoJson(req) {
  return new Promise((resolve, reject) => {
    const chunks = [];
    let total = 0;

    req.on("data", (chunk) => {
      total += chunk.length;
      if (total > MAX_BODY_BYTES) {
        reject(new UpstreamError("La petición excede el tamaño máximo permitido.", 413));
        req.destroy();
        return;
      }
      chunks.push(chunk);
    });

    req.on("end", () => {
      const raw = Buffer.concat(chunks).toString("utf8");
      try {
        resolve(JSON.parse(raw));
      } catch {
        reject(new UpstreamError("JSON inválido en el cuerpo de la petición.", 400));
      }
    });

    req.on("error", () => {
      reject(new UpstreamError("Error al leer el cuerpo de la petición.", 400));
    });
  });
}

function crearServidor() {
  return http.createServer(async (req, res) => {
    const url = new URL(req.url || "/", `http://${req.headers.host || "localhost"}`);

    if (req.method === "OPTIONS") {
      res.writeHead(204, CORS_HEADERS);
      res.end();
      return;
    }

    if (url.pathname !== "/sugerir" && url.pathname !== "/procesar" && url.pathname !== "/plan") {
      enviarJson(res, 404, { error: "Ruta no encontrada." });
      return;
    }

    if (req.method !== "POST") {
      enviarJson(res, 405, { error: "Método no permitido. Usa POST." });
      return;
    }

    let body;
    try {
      body = await leerCuerpoJson(req);
    } catch (err) {
      enviarJson(res, err.statusCode || 400, { error: err.message });
      return;
    }

    if (url.pathname === "/sugerir") {
      const errorValidacion = validarPeticion(body);
      if (errorValidacion) {
        enviarJson(res, 400, { error: errorValidacion });
        return;
      }
      try {
        const sugerencia = await sugerirPresentacion(body);
        enviarJson(res, 200, sugerencia);
      } catch (err) {
        const status = err instanceof UpstreamError ? err.statusCode : 502;
        enviarJson(res, status, { error: err.message || "Error al generar la sugerencia." });
      }
      return;
    }

    if (url.pathname === "/plan") {
      const errorPlan = validarPeticionPlan(body);
      if (errorPlan) {
        enviarJson(res, 400, { error: errorPlan });
        return;
      }
      try {
        enviarJson(res, 200, await dirigirMaquetacion(body));
      } catch (err) {
        const status = err instanceof UpstreamError ? err.statusCode : 502;
        enviarJson(res, status, { error: err.message || "Error al generar el plan." });
      }
      return;
    }

    // url.pathname === "/procesar"
    const errorValidacion = validarPeticionProcesar(body);
    if (errorValidacion) {
      enviarJson(res, 400, { error: errorValidacion });
      return;
    }
    try {
      const resultado = await procesarDocumento(body);
      enviarJson(res, 200, resultado);
    } catch (err) {
      const status = err instanceof UpstreamError ? err.statusCode : 502;
      enviarJson(res, status, { error: err.message || "Error al procesar el documento." });
    }
  });
}

if (require.main === module) {
  const server = crearServidor();
  server.listen(PORT, () => {
    const model = (process.env.DRAFTY_MODEL || DEFAULT_MODEL).trim();
    console.log(
      `Drafty servidor escuchando en http://localhost:${PORT} (/sugerir, /procesar, /plan · modelo: ${model})`
    );
  });
}

module.exports = {
  crearServidor,
  llamarModelo,
  sugerirPresentacion,
  procesarDocumento,
  dirigirMaquetacion,
  construirPlan,
  validarPeticion,
  validarPeticionProcesar,
  esRespuestaValida,
  esProcesamientoValido,
  parsearJsonModelo,
};
