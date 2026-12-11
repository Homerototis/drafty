'use strict';

const fs = require('node:fs/promises');
const path = require('node:path');
const readline = require('node:readline');
const { withProject, validate } = require('./editorial.js');

const listed = [
  { name: 'leer_borrador', description: 'Lee el borrador del proyecto elegido al iniciar Drafty.', inputSchema: { type: 'object', properties: {}, additionalProperties: false } },
  { name: 'listar_fuentes', description: 'Lista las citas del proyecto con su ID, página y extracto literal.', inputSchema: { type: 'object', properties: {}, additionalProperties: false } },
  {
    name: 'proponer_plan', description: 'Valida un LayoutPlan y lo deja en un archivo para revisión.',
    inputSchema: { type: 'object', properties: { plan: { type: 'object' } }, required: ['plan'], additionalProperties: false },
  },
];

function reply(value) {
  process.stdout.write(JSON.stringify({ jsonrpc: '2.0', ...value }) + '\n');
}

const protocols = new Set(['2025-11-25', '2025-06-18', '2025-03-26', '2024-11-05']);
const asText = (value, isError = false) => ({
  content: [{ type: 'text', text: typeof value === 'string' ? value : JSON.stringify(value) }],
  ...(isError ? { isError: true } : {}),
});

async function stdio(projectFile, pendingPlan) {
  if (!projectFile || !pendingPlan || path.resolve(projectFile) === path.resolve(pendingPlan)) {
    throw new Error('Uso: node servidor/editorial-mcp.js PROYECTO.json PROPUESTA.json');
  }
  const project = JSON.parse(await fs.readFile(projectFile, 'utf8'));
  const messages = readline.createInterface({ input: process.stdin, crlfDelay: Infinity });
  let initialized = false;
  for await (const line of messages) {
    let message;
    try { message = JSON.parse(line); }
    catch { reply({ id: null, error: { code: -32700, message: 'JSON inválido.' } }); continue; }
    if (!message || message.jsonrpc !== '2.0' || typeof message.method !== 'string') {
      reply({ id: message?.id ?? null, error: { code: -32600, message: 'Solicitud inválida.' } });
      continue;
    }
    if (!Object.hasOwn(message, 'id')) continue;
    const { method, id, params } = message;
    let result;
    if (method === 'initialize') {
      initialized = true;
      const protocolVersion = protocols.has(params?.protocolVersion) ? params.protocolVersion : '2025-11-25';
      result = { protocolVersion, capabilities: { tools: {} }, serverInfo: { name: 'drafty-editorial', version: '0.1.0' } };
    } else if (method === 'ping') {
      result = {};
    } else if (!initialized) {
      reply({ id, error: { code: -32002, message: 'Inicializa MCP primero.' } }); continue;
    } else if (method === 'tools/list') {
      result = { tools: listed };
    } else if (method === 'tools/call') {
      try {
        switch (params?.name) {
          case 'leer_borrador':
            result = asText({ title: project.title, text: project.draft.text });
            break;
          case 'listar_fuentes':
            result = asText(project.draft.sources);
            break;
          case 'proponer_plan': {
            const plan = params.arguments?.plan;
            await withProject(project, (file, directory) => validate(file, directory, plan));
            await fs.writeFile(pendingPlan, JSON.stringify(plan, null, 2), { flag: 'wx' });
            result = asText('Plan validado y guardado para revisión en ' + pendingPlan);
            break;
          }
          default: result = asText('Herramienta desconocida.', true);
        }
      } catch {
        result = asText('No se guardó la propuesta. Revisa el plan o el archivo de destino.', true);
      }
    } else {
      reply({ id, error: { code: -32601, message: 'Método desconocido.' } }); continue;
    }
    reply({ id, result });
  }
}
stdio(process.argv[2], process.argv[3]).catch(error => {
  process.stderr.write(error.message + '\n');
  process.exitCode = 1;
});
