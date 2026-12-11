#!/usr/bin/env node
/**
 * Drafty · servidor/mcp.js
 *
 * Servidor MCP (Model Context Protocol) local por stdio, sin dependencias externas.
 * Permite que el abogado conecte su propio agente (Claude, Cursor, Antigravity, etc.)
 * sin entregar claves API a Drafty, compartiendo exactamente el mismo contrato
 * `LayoutPlan` v1 y el mismo validador `construirPlan` de `servidor/sugerir.js`.
 *
 * Herramientas expuestas (AGENTS.md · «MCP, después de la demo» / Fase 4):
 *   - leer_borrador   Devuelve párrafos numerados, estilos y formatos disponibles.
 *   - listar_fuentes  Devuelve los documentos fuente citables con su ID y texto.
 *   - proponer_plan   Valida una propuesta del agente contra el borrador y las fuentes
 *                     produciendo un LayoutPlan v1 por rangos UTF-16 listo para revisión.
 *   - exportar_typst  Genera la composición editorial en Typst (.typ) para el plan validado.
 *
 * Variables de entorno opcionales:
 *   - DRAFTY_MCP_STATE     Ruta a un JSON con { title, text, sources, documents, chronology }.
 *   - DRAFTY_MCP_PLAN_OUT  Ruta donde guardar el último LayoutPlan v1 validado
 *                          (por defecto: /tmp/drafty-mcp-plan.json).
 *
 * Arranque:
 *   node servidor/mcp.js
 */

"use strict";

const fs = require("node:fs");
const path = require("node:path");
const { construirPlan } = require("./sugerir.js");
const { generarDocumentoTypst } = require("./typst-motor.js");

const ESTILOS_DISPONIBLES = [
  "casa",
  "editorial",
  "maximalista",
  "clasico",
  "arial",
  "rejilla2026",
  "accesible",
];
const FORMATOS_DISPONIBLES = ["carta", "oficio", "presentacion"];
const DEFAULT_PLAN_OUT = process.env.DRAFTY_MCP_PLAN_OUT || "/tmp/drafty-mcp-plan.json";

const CASO_POR_DEFECTO = {
  title: "Escrito de demanda",
  subtitle: "Caso ficticio para demostración",
  section: "Hechos",
  text: [
    "PRIMERO. El 6 de mayo la autoridad administrativa notificó el oficio de requerimiento para acreditar la personalidad en un plazo de tres días hábiles [[oficio-1]].",
    "SEGUNDO. El 9 de mayo, dentro del plazo concedido, la promovente presentó el escrito de cumplimiento, como consta en el sello de recepción [[acuse-1]].",
    "TERCERO. El 12 de mayo la autoridad tuvo por no presentada la respuesta al estimar erróneamente vencido el término legal [[resolucion-1]].",
  ].join("\n\n"),
  sources: [
    {
      id: "oficio-1",
      title: "Oficio de requerimiento · anexo 1",
      page: 1,
      excerpt:
        "Se requiere al promovente para que en el término de tres días hábiles acredite su personalidad, notificado el 6 de mayo.",
    },
    {
      id: "acuse-1",
      title: "Acuse de recepción · anexo 2",
      page: 1,
      excerpt: "Recibido el 9 de mayo en oficialía de partes, con anexo de escritura pública.",
    },
    {
      id: "resolucion-1",
      title: "Resolución · anexo 3",
      page: 2,
      excerpt:
        "Ciudad de México, a 12 de mayo. Se tiene por no presentada la respuesta por extemporánea.",
    },
  ],
  chronology: [
    {
      date: "6 de mayo",
      summary: "La autoridad requiere acreditar la personalidad en tres días hábiles.",
      sourceID: "oficio-1",
    },
    {
      date: "9 de mayo",
      summary: "Se presenta la respuesta al requerimiento.",
      sourceID: "acuse-1",
    },
    {
      date: "12 de mayo",
      summary: "La autoridad tiene por no presentada la respuesta.",
      sourceID: "resolucion-1",
    },
  ],
};

function dividirParrafos(texto) {
  return String(texto || "")
    .replace(/\r\n/g, "\n")
    .split(/\n\s*\n/)
    .map((p) => p.trim())
    .filter((p) => p.length > 0);
}

function cargarEstadoInicial() {
  const ruta = process.env.DRAFTY_MCP_STATE;
  if (ruta && fs.existsSync(ruta)) {
    try {
      const leido = JSON.parse(fs.readFileSync(ruta, "utf8"));
      return {
        title: leido.title || CASO_POR_DEFECTO.title,
        subtitle: leido.subtitle || CASO_POR_DEFECTO.subtitle,
        section: leido.section || CASO_POR_DEFECTO.section,
        text: typeof leido.text === "string" ? leido.text : CASO_POR_DEFECTO.text,
        sources: Array.isArray(leido.sources) ? leido.sources : CASO_POR_DEFECTO.sources,
        documents: Array.isArray(leido.documents) ? leido.documents : null,
        chronology: Array.isArray(leido.chronology) ? leido.chronology : CASO_POR_DEFECTO.chronology,
        ultimoPlan: null,
      };
    } catch {
      // Si el archivo falla al leerse, se usa el caso de demostración.
    }
  }
  return { ...CASO_POR_DEFECTO, documents: null, ultimoPlan: null };
}

const TOOLS = [
  {
    name: "leer_borrador",
    description:
      "Lee el borrador jurídico actual en Drafty: devuelve los párrafos indexados desde 0, los estilos editoriales y los formatos de página disponibles.",
    inputSchema: {
      type: "object",
      properties: {},
      additionalProperties: false,
    },
  },
  {
    name: "listar_fuentes",
    description:
      "Lista los documentos y fuentes citables del expediente con su id, título, página y texto literal.",
    inputSchema: {
      type: "object",
      properties: {},
      additionalProperties: false,
    },
  },
  {
    name: "proponer_plan",
    description:
      "Envía una propuesta de LayoutPlan v1 al validador de Drafty. Las frases de pullQuote, las cifras de stats y las cantidades de chart deben copiarse carácter por carácter del borrador o de las fuentes; nunca reescribas el texto del abogado.",
    inputSchema: {
      type: "object",
      properties: {
        style: { type: "string", enum: ESTILOS_DISPONIBLES },
        format: { type: "string", enum: FORMATOS_DISPONIBLES },
        chronologyAfterParagraph: { type: "integer", minimum: 0 },
        pullQuote: {
          type: ["object", "null"],
          properties: {
            paragraph: { type: "integer", minimum: 0 },
            quote: { type: "string" },
            accent: { type: "string" },
          },
          required: ["paragraph", "quote"],
        },
        stats: {
          type: "array",
          items: {
            type: "object",
            properties: {
              document: { type: "string" },
              figure: { type: "string" },
              context: { type: "string" },
            },
            required: ["document", "figure", "context"],
          },
        },
        chart: {
          type: ["object", "null"],
          properties: {
            bars: {
              type: "array",
              items: {
                type: "object",
                properties: {
                  paragraph: { type: "integer", minimum: 0 },
                  amount: { type: "string" },
                  label: { type: "string" },
                },
                required: ["paragraph", "amount", "label"],
              },
            },
          },
        },
        exhibitTitle: { type: "string", maxLength: 110 },
      },
      required: ["style", "format", "chronologyAfterParagraph"],
    },
  },
  {
    name: "exportar_typst",
    description:
      "Genera la composición editorial en formato Typst (.typ) para el último LayoutPlan v1 aprobado, en Carta, Oficio o Presentación 16:9.",
    inputSchema: {
      type: "object",
      properties: {
        acceptExhibitTitle: { type: "boolean" },
      },
      additionalProperties: false,
    },
  },
];

function crearManejadorMCP(estadoInicial = null) {
  const estado = estadoInicial || cargarEstadoInicial();

  function obtenerDocumentos() {
    if (Array.isArray(estado.documents) && estado.documents.length > 0) {
      return estado.documents;
    }
    return (estado.sources || []).map((s) => ({
      id: s.id,
      title: s.title,
      page: s.page ?? 1,
      text: s.excerpt || s.text || "",
    }));
  }

  function ejecutarHerramienta(name, args = {}) {
    const paragraphs = dividirParrafos(estado.text);
    const documents = obtenerDocumentos();

    if (name === "leer_borrador") {
      return {
        content: [
          {
            type: "text",
            text: JSON.stringify(
              {
                title: estado.title,
                paragraphCount: paragraphs.length,
                paragraphs: paragraphs.map((text, index) => ({ index, text })),
                styles: ESTILOS_DISPONIBLES,
                formats: FORMATOS_DISPONIBLES,
              },
              null,
              2
            ),
          },
        ],
      };
    }

    if (name === "listar_fuentes") {
      return {
        content: [
          {
            type: "text",
            text: JSON.stringify({ documents }, null, 2),
          },
        ],
      };
    }

    if (name === "proponer_plan") {
      const contextoPeticion = {
        paragraphs,
        styles: ESTILOS_DISPONIBLES,
        formats: FORMATOS_DISPONIBLES,
        documents,
      };
      const plan = construirPlan(args, contextoPeticion);
      if (!plan) {
        return {
          isError: true,
          content: [
            {
              type: "text",
              text: "Propuesta rechazada: verifica que style, format y chronologyAfterParagraph estén dentro de los valores permitidos y que exhibitTitle no supere 110 caracteres.",
            },
          ],
        };
      }

      estado.ultimoPlan = plan;
      try {
        fs.mkdirSync(path.dirname(DEFAULT_PLAN_OUT), { recursive: true });
        fs.writeFileSync(DEFAULT_PLAN_OUT, JSON.stringify(plan, null, 2), "utf8");
      } catch {
        // Si el entorno es de solo lectura, aún se devuelve el plan por MCP.
      }

      return {
        content: [
          {
            type: "text",
            text: JSON.stringify(
              {
                status: "pendiente_de_aprobacion_del_abogado",
                savedTo: DEFAULT_PLAN_OUT,
                plan,
              },
              null,
              2
            ),
          },
        ],
      };
    }

    if (name === "exportar_typst") {
      const typstSource = generarDocumentoTypst({
        title: estado.title,
        subtitle: estado.subtitle,
        section: estado.section,
        paragraphs,
        sources: estado.sources,
        documents,
        chronology: estado.chronology,
        plan: estado.ultimoPlan,
        acceptExhibitTitle: Boolean(args && args.acceptExhibitTitle),
      });
      return {
        content: [{ type: "text", text: typstSource }],
      };
    }

    return {
      isError: true,
      content: [{ type: "text", text: `Herramienta desconocida: ${String(name)}` }],
    };
  }

  function procesarMensaje(msg) {
    if (!msg || typeof msg !== "object") return null;

    // Notificaciones JSON-RPC (sin id) no llevan respuesta.
    if (msg.id === undefined || msg.id === null) {
      return null;
    }

    if (msg.method === "initialize") {
      const clientVersion =
        (msg.params && typeof msg.params.protocolVersion === "string" && msg.params.protocolVersion) ||
        "2024-11-05";
      return {
        jsonrpc: "2.0",
        id: msg.id,
        result: {
          protocolVersion: clientVersion,
          capabilities: { tools: {} },
          serverInfo: { name: "drafty-editorial-mcp", version: "1.0.0" },
        },
      };
    }

    if (msg.method === "ping") {
      return { jsonrpc: "2.0", id: msg.id, result: {} };
    }

    if (msg.method === "tools/list") {
      return { jsonrpc: "2.0", id: msg.id, result: { tools: TOOLS } };
    }

    if (msg.method === "tools/call") {
      const params = msg.params || {};
      const resultado = ejecutarHerramienta(params.name, params.arguments || {});
      return { jsonrpc: "2.0", id: msg.id, result: resultado };
    }

    return {
      jsonrpc: "2.0",
      id: msg.id,
      error: { code: -32601, message: `Método no soportado: ${String(msg.method)}` },
    };
  }

  return { procesarMensaje, ejecutarHerramienta, estado };
}

function iniciarStdio() {
  const { procesarMensaje } = crearManejadorMCP();
  let buffer = Buffer.alloc(0);

  function responder(payload, usarContentLength) {
    if (!payload) return;
    const json = JSON.stringify(payload);
    if (usarContentLength) {
      const len = Buffer.byteLength(json, "utf8");
      process.stdout.write(`Content-Length: ${len}\r\n\r\n${json}`);
    } else {
      process.stdout.write(`${json}\n`);
    }
  }

  process.stdin.on("data", (chunk) => {
    buffer = Buffer.concat([buffer, chunk]);

    while (buffer.length > 0) {
      const inicioTexto = buffer.subarray(0, Math.min(buffer.length, 64)).toString("utf8");
      if (/^Content-Length:/i.test(inicioTexto)) {
        const sepIdx = buffer.indexOf("\r\n\r\n");
        if (sepIdx === -1) return;
        const header = buffer.subarray(0, sepIdx).toString("utf8");
        const match = /Content-Length:\s*(\d+)/i.exec(header);
        if (!match) {
          buffer = buffer.subarray(sepIdx + 4);
          continue;
        }
        const bodyLen = Number(match[1]);
        const totalNeeded = sepIdx + 4 + bodyLen;
        if (buffer.length < totalNeeded) return;
        const rawJson = buffer.subarray(sepIdx + 4, totalNeeded).toString("utf8");
        buffer = buffer.subarray(totalNeeded);
        try {
          const resp = procesarMensaje(JSON.parse(rawJson));
          responder(resp, true);
        } catch {
          // Ignora tramas malformadas
        }
      } else {
        const nlIdx = buffer.indexOf("\n");
        if (nlIdx === -1) return;
        const linea = buffer.subarray(0, nlIdx).toString("utf8").trim();
        buffer = buffer.subarray(nlIdx + 1);
        if (!linea) continue;
        try {
          const resp = procesarMensaje(JSON.parse(linea));
          responder(resp, false);
        } catch {
          // Ignora líneas no JSON
        }
      }
    }
  });
}

if (require.main === module) {
  iniciarStdio();
}

module.exports = {
  ESTILOS_DISPONIBLES,
  FORMATOS_DISPONIBLES,
  TOOLS,
  crearManejadorMCP,
};
