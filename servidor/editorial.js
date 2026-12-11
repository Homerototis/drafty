'use strict';

const http = require('node:http');
const os = require('node:os');
const path = require('node:path');
const fs = require('node:fs/promises');
const { execFile } = require('node:child_process');
const { promisify } = require('node:util');
const { llamarModelo, parsearJsonModelo } = require('./sugerir.js');
const run = promisify(execFile);
const maxBytes = 8 * 1024 * 1024;
const formats = new Set(['carta', 'oficio', 'presentacion']);

async function withProject(project, work) {
  const directory = await fs.mkdtemp(path.join(os.tmpdir(), 'drafty-editorial-'));
  try {
    const projectFile = path.join(directory, 'proyecto.json');
    await fs.writeFile(projectFile, JSON.stringify(project));
    return await work(projectFile, directory);
  } finally {
    await fs.rm(directory, { recursive: true, force: true });
  }
}

function engine(...args) {
  const executable = process.env.DRAFTY_EDITORIAL_BIN || path.resolve(__dirname, '../.build/debug/DraftyEditorial');
  return run(executable, args, { timeout: 20000, maxBuffer: maxBytes });
}

async function validate(projectFile, directory, plan, operation = 'validar') {
  const file = path.join(directory, 'plan.json');
  await fs.writeFile(file, JSON.stringify(plan));
  return JSON.parse((await engine(operation, projectFile, file)).stdout);
}

async function planFromModel(projectFile, directory, project, format, model) {
  const baseline = JSON.parse((await engine('plan', projectFile, format)).stdout);
  const composition = await validate(projectFile, directory, baseline);
  const prompt = [
    'Devuelve solo JSON con claves plan y propuestas. El plan tiene el mismo contrato del plan base: conserva versión, formato y el orden de todos los párrafos.',
    'Puedes añadir quote {paragraph, range:{start,end}, accent?:{start,end}} y figures [{sourceID,range:{start,end}}] a pliegos narrativos. Todos los rangos son offsets UTF-16 de inicio inclusivo y fin exclusivo, sobre el párrafo literal sin renderizar o el extracto literal, respectivamente.',
    'Puedes proponer hasta tres textos en propuestas, como objetos {clase:"titulo"|"sumario"|"punto", texto:"…"}; no se integran con el plan. No inventes hechos, fechas ni cifras. No emitas HTML, CSS o Typst.',
  ].join(' ');
  const response = parsearJsonModelo(await model({
    system: prompt,
    user: JSON.stringify({
      plan: baseline,
      texto: project.draft.text,
      fuentes: project.draft.sources.map(({ id, excerpt }) => ({ id, excerpt })),
    }),
  }));
  const proposed = response?.plan;
  if (proposed?.format !== format) return { plan: baseline, propuestas: [], respaldo: true };
  try {
    await validate(projectFile, directory, proposed);
  } catch {
    return { plan: baseline, propuestas: [], respaldo: true };
  }
  const propuestas = Array.isArray(response.propuestas)
    ? response.propuestas.filter(item => ['titulo', 'sumario', 'punto'].includes(item?.clase)
      && typeof item.texto === 'string' && item.texto.trim().length > 0
      && item.texto.length <= 500).slice(0, 3).map(({ clase, texto }) => ({ clase, texto }))
    : [];
  return { plan: proposed, propuestas, respaldo: false, parrafos: composition.pages.flatMap(page => page.blocks).length };
}

async function bodyOf(request) {
  const chunks = [];
  let length = 0;
  for await (const chunk of request) {
    length += chunk.length;
    if (length > maxBytes) throw new Error('Petición demasiado grande.');
    chunks.push(chunk);
  }
  return JSON.parse(Buffer.concat(chunks).toString('utf8'));
}

function createEditorialServer(model = llamarModelo) {
  return http.createServer(async (req, res) => {
    // El motor y su editor comparten el mismo origen de loopback.
    const origin = req.headers.origin;
    if (!/^(127\.0\.0\.1|localhost)(:\d+)?$/.test(req.headers.host || '')
      || (origin && origin !== 'http://' + req.headers.host)) {
      res.writeHead(403).end();
      return;
    }
    function send(status, data, type = 'application/json; charset=utf-8') {
      res.writeHead(status, { 'Cache-Control': 'no-store', 'Content-Type': type });
      res.end(Buffer.isBuffer(data) ? data : JSON.stringify(data));
    }
    if (req.method === 'GET' && (req.url === '/' || req.url.startsWith('/?'))) {
      try {
        send(200, await fs.readFile(path.resolve(__dirname, '../index.html')), 'text/html; charset=utf-8');
      } catch {
        send(500, { error: 'No se pudo abrir Drafty.' });
      }
      return;
    }
    if (req.method !== 'POST' || !['/pdf', '/proponer-plan', '/validar-plan'].includes(req.url)) {
      send(404, { error: 'Ruta editorial desconocida.' });
      return;
    }
    let input;
    try {
      input = await bodyOf(req);
      if (!input?.project?.draft || !formats.has(input.format)) throw new Error('Proyecto o formato inválido.');
    } catch (error) {
      send(400, { error: error.message });
      return;
    }
    try {
      await withProject(input.project, async (projectFile, directory) => {
        if (req.url === '/validar-plan') {
          if (input.plan?.format !== input.format) throw new Error('Formato distinto.');
          const plan = await validate(projectFile, directory, input.plan, 'normalizar');
          send(200, { plan, propuestas: [], respaldo: false });
          return;
        }
        if (req.url === '/proponer-plan') {
          send(200, await planFromModel(projectFile, directory, input.project, input.format, model));
          return;
        }
        const planFile = path.join(directory, 'plan.json');
        const pdfFile = path.join(directory, 'documento.pdf');
        const defaultPlan = (await engine('plan', projectFile, input.format)).stdout;
        const accepted = input.plan?.format === input.format ? input.plan : JSON.parse(defaultPlan);
        await fs.writeFile(planFile, JSON.stringify(accepted));
        await engine('pdf', projectFile, planFile, pdfFile);
        send(200, await fs.readFile(pdfFile), 'application/pdf');
      });
    } catch (error) {
      send(error.statusCode || 422, { error: 'No se pudo completar la operación editorial. Comprueba el proyecto y la configuración del motor.' });
    }
  });
}

if (require.main === module) {
  createEditorialServer().listen(Number(process.env.DRAFTY_EDITORIAL_PORT || 8788), '127.0.0.1', () => {
    console.log('Motor editorial local disponible.');
  });
}

module.exports = { createEditorialServer, engine, validate, withProject };
