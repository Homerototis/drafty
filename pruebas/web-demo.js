// Recorre la prueba final de la demo sobre la versión web, en un navegador sin
// ventana. Necesita Node y Playwright (npm install playwright), y el puerto
// 8787 libre, porque levanta un endpoint de IA simulado.
//
//   node pruebas/web-demo.js
//
const { chromium } = require('playwright');
const http = require('http');
const fs = require('fs');
const path = require('path');
const os = require('os');
const BASE = 'file://' + path.resolve(__dirname, '..', 'index.html');
const URL = BASE + '?caso=ejemplo';
const DOCX = path.resolve(__dirname, '..', 'ejemplos', 'requerimiento-simulado.docx');
const OUT = fs.mkdtempSync(path.join(os.tmpdir(), 'drafty-web-'));
let failed = 0;
function ok(name, cond, extra) { if (!cond) failed++; console.log((cond ? 'ok   ' : 'FAIL ') + name + (cond ? '' : '  → ' + JSON.stringify(extra))); }

let mode = 'valid';
let lastRequest = null;
const server = http.createServer((req, res) => {
  const cors = { 'Access-Control-Allow-Origin': '*', 'Access-Control-Allow-Headers': 'Content-Type', 'Access-Control-Allow-Methods': 'POST, OPTIONS' };
  if (req.method === 'OPTIONS') { res.writeHead(204, cors); return res.end(); }
  let body = ''; req.on('data', c => body += c); req.on('end', () => {
    lastRequest = JSON.parse(body);
    if (mode === '502') { res.writeHead(502, cors); return res.end('{}'); }
    if (mode === 'slow') { return; }
    const payload = mode === 'valid' ? { style: 'clasico', chronologyAfterParagraph: 1 }
      : mode === 'badstyle' ? { style: 'barroco', chronologyAfterParagraph: 1 }
      : mode === 'badpara' ? { style: 'clasico', chronologyAfterParagraph: 9 }
      : 'nada';
    res.writeHead(200, { ...cors, 'Content-Type': 'application/json' }); res.end(JSON.stringify(payload));
  });
});

(async () => {
  await new Promise(r => server.listen(8787, r));
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: 1440, height: 900 } });
  const errors = []; const requests = [];
  page.on('pageerror', e => errors.push(String(e)));
  page.on('console', m => { if (m.type() === 'error') errors.push(m.text()); });
  page.on('request', r => requests.push(r.url()));
  await page.goto(URL);
  await page.evaluate(() => { window.__events = 0; document.addEventListener('drafty:draftchange', () => window.__events++); });
  const draftValue = () => page.$eval('#draft', e => e.value);
  const original = await draftValue();

  // Estado inicial
  ok('inicial: dos notas en orden', JSON.stringify(await page.$$eval('.note-ref', b => b.map(x => x.textContent + ':' + x.dataset.sourceId))) === '["1:oficio-1","2:resolucion-1"]');
  ok('inicial: lista de notas con título y página', (await page.$$eval('ol.notes li button', b => b.map(x => x.textContent))).join('|') === 'Oficio de requerimiento · anexo 1, p. 1.|Resolución · anexo 3, p. 2.');
  ok('inicial: sin cronología', await page.$('#pres-chronology') === null);
  ok('inicial: propuesta y selector de párrafo ocultos de verdad', await page.evaluate(() => ['pres-proposal', 'pres-chrono-where'].every(id => getComputedStyle(document.getElementById(id)).display === 'none')));
  ok('inicial: la llamada de nota va pegada al texto', await page.$eval('#pres-document p.para', e => e.textContent.endsWith('personalidad.1')));

  // Diseño editorial: glosas, entrada de párrafo y origen de las fuentes
  ok('editorial: estilo por defecto', await page.$eval('#pres-document', e => e.classList.contains('style-editorial')));
  ok('editorial: glosa junto al párrafo que cita', await page.evaluate(() => { const g = document.querySelector('#pres-document .row .row-glosas'); return g && getComputedStyle(g).display !== 'none' && g.textContent.includes('1. Oficio de requerimiento · anexo 1, p. 1') && g.closest('.row').querySelector('p.para').textContent.startsWith('PRIMERO.'); }));
  ok('editorial: glosa al margen cuando hay ancho', await page.evaluate(() => { const r = document.querySelector('#pres-document .row'); const p = r.querySelector('p.para').getBoundingClientRect(); const g = r.querySelector('.row-glosas').getBoundingClientRect(); return g.left >= p.right; }));
  ok('editorial: párrafo sin cita no lleva glosa', await page.evaluate(() => document.querySelectorAll('#pres-document .row')[1].querySelector('.row-glosas') === null));
  ok('editorial: entrada de párrafo destacada', (await page.$$eval('#pres-document .lead', n => n.map(x => x.textContent))).join() === 'PRIMERO.,SEGUNDO.,TERCERO.');
  ok('editorial: columna de lectura de 62 caracteres como máximo', await page.evaluate(() => { const p = document.querySelector('#pres-document p.para'); const ch = parseFloat(getComputedStyle(p).fontSize) * 0.5; return p.getBoundingClientRect().width <= 62 * ch * 1.15; }));
  await page.click('#pres-document .row-glosas button');
  ok('editorial: la glosa abre su fuente', await page.evaluate(() => document.activeElement.id) === 'oficio-1');
  ok('fuentes: cada una muestra su origen y su botón', await page.evaluate(() => [...document.querySelectorAll('.source')].every(s => s.querySelector('.source-origin').textContent === 'Ejemplo ficticio' && s.querySelector('.cite-button'))));

  // 1. Escribir en medio y citar el acuse al final de la frase
  const anchor = 'dentro del plazo concedido.';
  const pos = original.indexOf(anchor) + anchor.length;
  await page.$eval('#draft', (e, p) => { e.focus(); e.setSelectionRange(p, p); }, pos);
  const sentence = ' El 9 de mayo se entregó en la oficialía.';
  await page.keyboard.type(sentence);
  const evBefore = await page.evaluate(() => window.__events);
  await page.click('#acuse-1 .cite-button');
  const afterCite = await draftValue();
  const expected = original.slice(0, pos) + sentence + '[[acuse-1]]' + original.slice(pos);
  ok('1: token en el cursor', afterCite === expected, afterCite);
  ok('1: cursor justo después del token', await page.$eval('#draft', e => e.selectionStart === e.selectionEnd && e.selectionStart) === pos + sentence.length + '[[acuse-1]]'.length);
  ok('1: foco de vuelta en el borrador', await page.evaluate(() => document.activeElement.id) === 'draft');
  ok('1: un evento por la cita', (await page.evaluate(() => window.__events)) - evBefore === 1, await page.evaluate(() => window.__events) - evBefore);
  ok('1: IDs de fuentes intactos', JSON.stringify(await page.evaluate(() => window.drafty.getDraft().sources.map(s => s.id))) === '["oficio-1","acuse-1","resolucion-1"]');
  await page.keyboard.type(' Sigo escribiendo.');
  ok('1: se puede seguir escribiendo tras la cita', (await draftValue()).includes('[[acuse-1]] Sigo escribiendo.'));
  ok('1: notas renumeradas por aparición', JSON.stringify(await page.$$eval('.note-ref', b => b.map(x => x.textContent + ':' + x.dataset.sourceId))) === '["1:oficio-1","2:acuse-1","3:resolucion-1"]');

  // 2. Abrir la nota del acuse
  await page.click('.note-ref[data-source-id="acuse-1"]');
  ok('2: enfoca el acuse', await page.evaluate(() => document.activeElement.id) === 'acuse-1');
  ok('2: solo el acuse resaltado', JSON.stringify(await page.$$eval('.source.is-focused', e => e.map(x => x.id))) === '["acuse-1"]');
  ok('2: pasaje «Recibido el 9 de mayo»', (await page.$eval('.source.is-focused .source-excerpt', e => e.textContent)).includes('Recibido el 9 de mayo'));

  // 3. Cronología
  const beforeChrono = await draftValue();
  await page.click('#pres-chrono-toggle');
  ok('3: cronología con tres filas', (await page.$$('#pres-chronology tbody tr')).length === 3);
  ok('3: tras el último párrafo por defecto', await page.evaluate(() => { const t = document.getElementById('pres-chronology'); const paras = [...document.querySelectorAll('#pres-document p.para')]; return t.closest('.row').previousElementSibling.contains(paras[paras.length - 1]); }));
  await page.selectOption('#pres-chrono-after', '0');
  ok('3: se mueve tras el párrafo 1', await page.evaluate(() => document.getElementById('pres-chronology').closest('.row').previousElementSibling.contains(document.querySelector('#pres-document p.para'))));
  await page.click('.note-ref[data-source-id="oficio-1"]');
  await page.click('#pres-chronology button[data-source-id="acuse-1"]');
  ok('3: la fila abre el acuse', await page.evaluate(() => document.activeElement.id === 'acuse-1' && document.querySelectorAll('.source.is-focused').length === 1));
  ok('3: la fila muestra título y página', (await page.$eval('#pres-chronology button[data-source-id="acuse-1"]', e => e.textContent)) === 'Acuse de recepción · anexo 2, p. 1');
  await page.selectOption('#pres-style', 'clasico');
  ok('3: cambia el estilo', await page.$eval('#pres-document', e => e.classList.contains('style-clasico')));
  ok('3: el estilo clásico no muestra glosas', await page.$$eval('.row-glosas', n => n.every(x => getComputedStyle(x).display === 'none')));
  for (const id of ['maximalista', 'arial', 'rejilla2026', 'editorial']) {
    await page.selectOption('#pres-style', id);
    ok('3: estilo ' + id, await page.$eval('#pres-document', (e, id) => e.classList.contains('style-' + id), id));
  }
  await page.check('#pres-grid');
  ok('3: la rejilla se puede mostrar', await page.$eval('#pres-document', e => e.classList.contains('show-grid') && getComputedStyle(e).backgroundImage.includes('gradient')));
  await page.uncheck('#pres-grid');
  ok('3: la hoja tiene proporción de página carta', await page.$eval('#pres-document', e => { const r = e.getBoundingClientRect(); return r.width <= 816 && r.height >= 1056; }));
  ok('3: el borrador no cambia con la presentación', (await draftValue()) === beforeChrono);

  // 4. Impresión
  await page.emulateMedia({ media: 'print' });
  const vis = await page.evaluate(() => Object.fromEntries(['.app-header', '#editor-pane', '#source-pane', '.pres-toolbar', '#pres-document'].map(s => [s, getComputedStyle(document.querySelector(s)).display !== 'none'])));
  ok('4: al imprimir solo queda la demanda', JSON.stringify(vis) === '{".app-header":false,"#editor-pane":false,"#source-pane":false,".pres-toolbar":false,"#pres-document":true}', vis);
  await page.pdf({ path: path.join(OUT, 'demanda.pdf'), format: 'A4' });
  await page.screenshot({ path: path.join(OUT, 'web-print.png'), fullPage: true });
  await page.emulateMedia({ media: 'screen' });

  // 5. Tokens desconocidos, repetidos y mal formados
  await page.$eval('#draft', e => { e.focus(); e.select(); });
  await page.keyboard.type('Uno [[resolucion-1]] dos [[nadie-9]] tres [[resolucion-1]] cuatro [[Acuse-1]].');
  await page.keyboard.press('Enter'); await page.keyboard.press('Enter');
  await page.keyboard.type('Cinco [[acuse-1]]');
  ok('5: número reutilizado', JSON.stringify(await page.$$eval('.note-ref', b => b.map(x => x.textContent))) === '["1","1","2"]');
  ok('5: token desconocido marcado y sin enlace', await page.evaluate(() => { const m = document.querySelectorAll('.token-unknown'); return m.length === 1 && m[0].textContent === '[[nadie-9]]' && !m[0].closest('button'); }));
  ok('5: token mal formado queda como texto', (await page.$eval('#pres-document p.para', e => e.textContent)).includes('[[Acuse-1]]'));
  ok('5: cronología se ajusta al número de párrafos', await page.$('#pres-chronology') !== null && await page.$eval('#pres-chrono-after', e => e.options.length) === 2);

  // 6. Reemplazo de selección, inicio, final y deshacer
  await page.$eval('#draft', e => { e.focus(); e.select(); });
  await page.keyboard.type('uno dos tres');
  await page.$eval('#draft', e => e.setSelectionRange(4, 7));
  await page.click('#oficio-1 .cite-button');
  ok('6: sustituye la selección', (await draftValue()) === 'uno [[oficio-1]] tres');
  await page.keyboard.press('Control+z');
  ok('6: deshacer retira la cita', (await draftValue()) === 'uno dos tres', await draftValue());
  await page.$eval('#draft', e => e.setSelectionRange(0, 0));
  await page.click('#acuse-1 .cite-button');
  await page.$eval('#draft', e => e.setSelectionRange(e.value.length, e.value.length));
  await page.click('#resolucion-1 .cite-button');
  ok('6: inicio y final', (await draftValue()) === '[[acuse-1]]uno dos tres[[resolucion-1]]', await draftValue());
  await page.focus('#oficio-1 .cite-button');
  await page.$eval('#draft', e => e.setSelectionRange(11, 11));
  await page.focus('#oficio-1 .cite-button');
  await page.keyboard.press('Enter');
  ok('6: citar con teclado', (await draftValue()) === '[[acuse-1]][[oficio-1]]uno dos tres[[resolucion-1]]' && await page.evaluate(() => document.activeElement.id) === 'draft', await draftValue());
  ok('6: openSource con ID inexistente devuelve false', await page.evaluate(() => window.drafty.openSource('nope')) === false);

  // 6b. Caja de texto
  await page.$eval('#draft', e => { e.focus(); e.select(); });
  await page.keyboard.type('Uno.');
  await page.keyboard.press('Enter'); await page.keyboard.press('Enter');
  await page.keyboard.type('> Idea central del escrito. [[acuse-1]]');
  ok('caja: el párrafo con «> » se maqueta como caja', await page.evaluate(() => { const c = document.querySelectorAll('#pres-document .caja'); return c.length === 1 && c[0].textContent === 'Idea central del escrito.1'; }));
  ok('caja: el borrador conserva el «> »', (await draftValue()).includes('> Idea central'));

  // 6c. Añadir fuentes: internet, mi computadora y Google Drive
  await page.reload();
  await page.click('#ed-add summary');
  await page.fill('#ed-add-title', 'Aviso de inicio · Autoridad Investigadora');
  await page.fill('#ed-add-url', 'javascript:alert(1)');
  await page.fill('#ed-add-excerpt', 'Se inicia la investigación de oficio.');
  await page.click('#ed-add-form button[type=submit]');
  ok('añadir: rechaza un enlace que no es http', (await page.$eval('#ed-add-status', e => e.textContent)).includes('http') && (await page.$$('.source')).length === 3);
  await page.fill('#ed-add-url', 'https://example.org/aviso');
  await page.fill('#ed-add-page', '2');
  await page.fill('#ed-add-date', '14 de septiembre');
  await page.fill('#ed-add-fact', 'Se publica el aviso de inicio.');
  await page.click('#ed-add-form button[type=submit]');
  const webId = 'aviso-de-inicio-autorida-1';
  ok('añadir: fuente de internet con ID válido', await page.evaluate(id => { const s = document.getElementById(id); return !!s && /^[a-z0-9-]+$/.test(id) && s.querySelector('.source-origin').textContent === 'Internet' && s.querySelector('.source-meta a').href === 'https://example.org/aviso' && s.querySelector('.source-meta a').rel.includes('noopener') && document.activeElement === s; }, webId), await page.$$eval('.source', n => n.map(x => x.id)));
  ok('añadir: getDraft la incluye', await page.evaluate(id => { const s = window.drafty.getDraft().sources.find(x => x.id === id); return s && s.page === 2 && s.origin === 'web' && s.excerpt === 'Se inicia la investigación de oficio.'; }, webId));
  await page.$eval('#draft', e => { e.focus(); e.setSelectionRange(e.value.length, e.value.length); });
  await page.click('#' + webId + ' .cite-button');
  ok('añadir: se puede citar y aparece como nota 3', (await draftValue()).endsWith('[[' + webId + ']]') && (await page.$$eval('.note-ref', b => b.map(x => x.textContent))).join() === '1,2,3');
  ok('añadir: la lista final muestra origen y enlace', /^Internet · https:\/\/example\.org\/aviso · consultado el \d{1,2} de [a-z]+ de \d{4}$/.test((await page.$$eval('ol.notes .note-origin', n => n.map(x => x.textContent))).pop()));
  ok('añadir: el panel muestra la fecha de consulta', /consultado el \d{1,2} de [a-z]+ de \d{4}/.test(await page.$eval('#' + webId + ' .source-meta', e => e.textContent)));
  await page.click('#pres-chrono-toggle');
  ok('añadir: su hecho entra en la cronología', (await page.$$('#pres-chronology tbody tr')).length === 4 && (await page.$eval('#pres-chronology tbody tr:last-child', e => e.textContent)).includes('Se publica el aviso de inicio.'));
  await page.click('#ed-add summary');
  await page.selectOption('#ed-add-origin', 'computadora');
  ok('añadir: «Mi computadora» pide archivo y no enlace', await page.evaluate(() => !document.getElementById('ed-add-file-label').hidden && document.getElementById('ed-add-url-label').hidden));
  const localFile = path.join(OUT, 'Contrato de suministro.txt');
  fs.writeFileSync(localFile, 'CLÁUSULA SEXTA. El proveedor entregará los vales dentro de los cinco días siguientes al pedido.\n');
  await page.setInputFiles('#ed-add-file', localFile);
  await page.waitForFunction(() => document.getElementById('ed-add-excerpt').value.length > 0);
  ok('añadir: lee el archivo de la computadora', await page.evaluate(() => document.getElementById('ed-add-title').value === 'Contrato de suministro' && document.getElementById('ed-add-excerpt').value.startsWith('CLÁUSULA SEXTA.')));
  await page.click('#ed-add-form button[type=submit]');
  ok('añadir: fuente de mi computadora sin enlace', await page.evaluate(() => { const s = document.getElementById('contrato-de-suministro-1'); return !!s && s.querySelector('.source-origin').textContent === 'Mi computadora' && !s.querySelector('.source-meta a') && s.getAttribute('data-file') === 'Contrato de suministro.txt' && /cargado el/.test(s.querySelector('.source-meta').textContent); }));
  await page.click('#ed-add summary');
  await page.selectOption('#ed-add-origin', 'drive');
  await page.fill('#ed-add-title', 'Minuta de reunión');
  await page.fill('#ed-add-url', 'https://docs.google.com/document/d/abc/edit');
  await page.fill('#ed-add-excerpt', 'Se acordó responder el requerimiento.');
  await page.click('#ed-add-form button[type=submit]');
  ok('añadir: fuente de Google Drive con enlace', await page.evaluate(() => { const s = document.getElementById('minuta-de-reunion-1'); return !!s && s.querySelector('.source-origin').textContent === 'Google Drive' && s.querySelector('.source-meta a').href.startsWith('https://docs.google.com/'); }));
  await page.click('#ed-add summary');
  await page.fill('#ed-add-title', 'Minuta de reunión');
  await page.fill('#ed-add-excerpt', '<img src=x onerror=alert(1)> texto');
  await page.click('#ed-add-form button[type=submit]');
  ok('añadir: IDs únicos y el contenido se trata como texto', await page.evaluate(() => { const s = document.getElementById('minuta-de-reunion-2'); return !!s && s.querySelector('img') === null && s.querySelector('.source-excerpt').textContent.startsWith('<img'); }));
  await page.screenshot({ path: path.join(OUT, 'web-fuentes.png') });

  // 6d. Caso del requerimiento: empieza sin fuentes y se arma en vivo
  const cna = await browser.newPage({ viewport: { width: 1440, height: 900 } });
  cna.on('pageerror', e => errors.push(String(e)));
  await cna.goto(BASE);
  ok('caso: por defecto abre el del requerimiento, sin fuentes', await cna.evaluate(() => window.drafty.caseId === 'cna' && window.drafty.getDraft().sources.length === 0 && document.getElementById('ed-case').value === 'cna' && document.getElementById('draft').value.startsWith('PRIMERO. Club Deportivo Ejemplo')));
  ok('caso: título propio y caja de texto', await cna.evaluate(() => document.querySelector('#pres-document h3').textContent === 'Desahogo de requerimiento de información' && document.querySelectorAll('#pres-document .caja').length === 1 && document.getElementById('pres-chrono-toggle').disabled));
  await cna.fill('#pres-title', 'Respuesta del club');
  ok('caso: el título se puede cambiar', await cna.$eval('#pres-document h3', e => e.textContent) === 'Respuesta del club');
  await cna.click('#ed-add summary');
  await cna.selectOption('#ed-add-origin', 'computadora');
  await cna.setInputFiles('#ed-add-file', DOCX);
  await cna.waitForFunction(() => document.getElementById('ed-add-excerpt').value.length > 0 || document.getElementById('ed-add-status').textContent.length > 0);
  const docxText = await cna.$eval('#ed-add-excerpt', e => e.value);
  ok('Word: lee el .docx de la computadora', docxText.startsWith('DOCUMENTO SIMULADO') && docxText.includes('REQUERIMIENTO DE INFORMACIÓN') && docxText.includes('diez días hábiles'), docxText.slice(0, 200) + ' | ' + await cna.$eval('#ed-add-status', e => e.textContent));
  ok('Word: recupera la numeración de las diez preguntas', /\n1\. Describa la estructura corporativa/.test(docxText) && /\n10\. Señale los obstáculos/.test(docxText) && !/\n11\. /.test(docxText));
  await cna.fill('#ed-add-title', 'Requerimiento de información');
  await cna.fill('#ed-add-date', '17 de noviembre');
  await cna.fill('#ed-add-fact', 'Se notifica el requerimiento al club.');
  await cna.click('#ed-add-form button[type=submit]');
  ok('caso: la primera fuente quita el aviso de panel vacío', await cna.evaluate(() => !document.getElementById('ed-sources-empty') && !!document.getElementById('requerimiento-de-informa-1')));
  const firstEnd = (await cna.$eval('#draft', e => e.value)).indexOf('que le fue notificado.') + 'que le fue notificado.'.length;
  await cna.$eval('#draft', (e, p) => { e.focus(); e.setSelectionRange(p, p); }, firstEnd);
  await cna.click('#requerimiento-de-informa-1 .cite-button');
  ok('caso: se cita el Word y aparece su glosa', await cna.evaluate(() => { const g = document.querySelector('#pres-document .row .row-glosas'); return !!g && g.textContent.includes('1. Requerimiento de información, p. 1'); }));
  await cna.click('#pres-chrono-toggle');
  ok('caso: la cronología se arma con la fuente añadida', (await cna.$$('#pres-chronology tbody tr')).length === 1);
  await cna.screenshot({ path: path.join(OUT, 'web-caso.png') });
  await cna.selectOption('#ed-case', 'ejemplo');
  await cna.waitForFunction(() => window.drafty && window.drafty.caseId === 'ejemplo');
  ok('caso: el selector cambia al ejemplo del oficio', (await cna.$$('.source')).length === 3);
  await cna.close();

  // 7. Borrador vacío
  await page.$eval('#draft', e => { e.focus(); e.select(); });
  await page.keyboard.press('Backspace');
  ok('7: borrador vacío', await page.$eval('#pres-document', e => e.textContent.includes('El borrador está vacío.')));
  await page.click('#pres-suggest');
  ok('7: no pide propuesta sin párrafos', (await page.$eval('#pres-status', e => e.textContent)).includes('al menos un párrafo'));

  // 8. Propuesta de IA
  await page.reload();
  const start = await draftValue();
  mode = 'valid';
  await page.click('#pres-suggest');
  await page.waitForSelector('#pres-proposal:not([hidden])');
  ok('8: petición con las claves del contrato', JSON.stringify(Object.keys(lastRequest)) === '["text","sourceIds","styles","paragraphCount"]' && lastRequest.paragraphCount === 3 && lastRequest.text === start && JSON.stringify(lastRequest.styles) === '["editorial","maximalista","clasico","arial","rejilla2026"]', lastRequest);
  ok('8: muestra la propuesta sin aplicarla', (await page.$eval('#pres-proposal-text', e => e.textContent)) === 'Propuesta: estilo Clásico, con la cronología después del párrafo 2.' && await page.$('#pres-chronology') === null && await page.$eval('#pres-document', e => e.classList.contains('style-editorial')));
  await page.screenshot({ path: path.join(OUT, 'web-proposal.png') });
  await page.click('#pres-proposal-apply');
  ok('8: aplicar pone estilo y cronología', await page.evaluate(() => document.getElementById('pres-document').classList.contains('style-clasico') && document.getElementById('pres-chronology').closest('.row').previousElementSibling.contains(document.querySelectorAll('#pres-document p.para')[1]) && document.getElementById('pres-proposal').hidden));
  ok('8: el borrador sigue igual', (await draftValue()) === start);
  await page.reload();
  await page.click('#pres-suggest'); await page.waitForSelector('#pres-proposal:not([hidden])');
  await page.click('#pres-proposal-dismiss');
  ok('8: descartar no cambia nada', await page.evaluate(() => document.getElementById('pres-chronology') === null && document.getElementById('pres-document').classList.contains('style-editorial')));
  for (const [m, text] of [['badstyle', 'respuesta no válida'], ['badpara', 'respuesta no válida'], ['garbage', 'respuesta no válida'], ['502', 'estado 502']]) {
    mode = m;
    await page.click('#pres-suggest');
    await page.waitForFunction(() => !document.getElementById('pres-suggest').disabled);
    const status = await page.$eval('#pres-status', e => e.textContent);
    ok('8: ' + m + ' → aviso y salida manual', status.includes(text) && status.includes('a mano') && await page.$eval('#pres-proposal', e => e.hidden), status);
  }
  mode = 'slow';
  const t0 = Date.now();
  await page.click('#pres-suggest');
  await page.waitForFunction(() => !document.getElementById('pres-suggest').disabled, null, { timeout: 15000 });
  ok('8: corta a los 10 segundos', (await page.$eval('#pres-status', e => e.textContent)).includes('tardó más de 10 segundos') && Date.now() - t0 < 12000, Date.now() - t0);
  await new Promise(r => { server.closeAllConnections(); server.close(r); });
  await page.click('#pres-suggest');
  await page.waitForFunction(() => !document.getElementById('pres-suggest').disabled);
  ok('8: sin servidor → aviso', (await page.$eval('#pres-status', e => e.textContent)).includes('no hay conexión'));
  await page.click('#pres-chrono-toggle');
  ok('8: «Insertar cronología» sigue funcionando sin IA', (await page.$$('#pres-chronology tbody tr')).length === 3);

  const external = requests.filter(u => !u.startsWith('file:') && !u.startsWith('http://localhost:8787/'));
  ok('sin recursos de red', external.length === 0, external);
  const unexpected = errors.filter(e => !/Failed to load resource|ERR_CONNECTION_REFUSED|502/.test(e));
  ok('sin errores de script', unexpected.length === 0, unexpected);

  // Capturas
  await page.reload();
  await page.click('#acuse-1 .cite-button');
  await page.click('#pres-chrono-toggle');
  await page.click('.note-ref[data-source-id="acuse-1"]');
  await page.screenshot({ path: path.join(OUT, 'web-light.png') });
  const dark = await browser.newPage({ viewport: { width: 1440, height: 900 }, colorScheme: 'dark' });
  await dark.goto(URL); await dark.click('#pres-chrono-toggle'); await dark.selectOption('#pres-style', 'clasico'); await dark.click('.note-ref[data-source-id="oficio-1"]');
  await dark.screenshot({ path: path.join(OUT, 'web-dark.png') });
  const narrow = await browser.newPage({ viewport: { width: 420, height: 800 } });
  await narrow.goto(URL); await narrow.click('#pres-chrono-toggle');
  ok('móvil: sin desbordamiento horizontal', await narrow.evaluate(() => document.documentElement.scrollWidth <= window.innerWidth), await narrow.evaluate(() => [document.documentElement.scrollWidth, window.innerWidth]));
  await narrow.screenshot({ path: path.join(OUT, 'web-narrow.png'), fullPage: true });
  await browser.close();
  console.log('Capturas y PDF en ' + OUT);
  console.log(failed ? `\n${failed} FALLOS` : '\nTODO PASA');
  process.exit(failed ? 1 : 0);
})().catch(e => { console.error(e); process.exit(2); });
