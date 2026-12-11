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
const URL = BASE + '?caso=ejemplo&estilo=editorial&continuo=1';
const DOCX = path.resolve(__dirname, '..', 'ejemplos', 'requerimiento-simulado.docx');
const OUT = fs.mkdtempSync(path.join(os.tmpdir(), 'drafty-web-'));
let failed = 0;
function ok(name, cond, extra) { if (!cond) failed++; console.log((cond ? 'ok   ' : 'FAIL ') + name + (cond ? '' : '  → ' + JSON.stringify(extra))); }

let mode = 'valid';
let lastRequest = null;
let lastProcess = null;
const server = http.createServer((req, res) => {
  const cors = { 'Access-Control-Allow-Origin': '*', 'Access-Control-Allow-Headers': 'Content-Type', 'Access-Control-Allow-Methods': 'POST, OPTIONS' };
  if (req.method === 'OPTIONS') { res.writeHead(204, cors); return res.end(); }
  let body = ''; req.on('data', c => body += c); req.on('end', () => {
    if (req.url === '/procesar') {
      lastProcess = JSON.parse(body);
      if (mode !== 'procesar-on') { res.writeHead(404, cors); return res.end('{}'); }
      res.writeHead(200, { ...cors, 'Content-Type': 'application/json' });
      return res.end(JSON.stringify({ summary: 'Resumen de prueba del agente.', date: '14 de septiembre de 2026' }));
    }
    lastRequest = JSON.parse(body);
    if (mode === 'plan-barras') {
      const p0 = lastRequest.paragraphs[1], p1 = lastRequest.paragraphs[2];
      const bar = (paragraph, text, amount, label) => ({ paragraph, amountStart: text.indexOf(amount), amountEnd: text.indexOf(amount) + amount.length, labelStart: text.indexOf(label), labelEnd: text.indexOf(label) + label.length });
      res.writeHead(200, { ...cors, 'Content-Type': 'application/json' });
      return res.end(JSON.stringify({ version: 1, style: 'casa', format: 'carta', chronologyAfterParagraph: 0, pullQuote: null, stats: [], chart: { type: 'bars', bars: [bar(1, p0, '$1,250,000.00', 'adeuda a mi representada'), bar(2, p1, '$310,000.00', 'mi representada le debe'), { paragraph: 1, amountStart: 0, amountEnd: 9, labelStart: 0, labelEnd: 5 }] }, exhibitTitle: '' }));
    }
    if (mode === 'plan' || mode === 'plan-malo') {
      const text = lastRequest.paragraphs[0];
      const quote = mode === 'plan' ? 'Club Deportivo Ejemplo, A.C., equipo de la segunda división' : 'una frase que no está en el párrafo';
      const start = Math.max(text.indexOf(quote), 0);
      res.writeHead(200, { ...cors, 'Content-Type': 'application/json' });
      return res.end(JSON.stringify({ version: 1, style: 'casa', format: 'oficio', chronologyAfterParagraph: 0, pullQuote: { paragraph: 0, start, end: mode === 'plan' ? start + quote.length : text.length + 50, accentStart: start, accentEnd: start + 22 }, stats: lastRequest.documents.length ? [{ document: lastRequest.documents[0].id, start: lastRequest.documents[0].text.indexOf('14 de septiembre'), end: lastRequest.documents[0].text.indexOf('14 de septiembre') + 16, contextStart: 0, contextEnd: lastRequest.documents[0].text.length }, { document: lastRequest.documents[0].id, start: 5, end: 9000, contextStart: 0, contextEnd: 9000 }, { document: 'no-existe', start: 0, end: 2, contextStart: 0, contextEnd: 4 }] : [], exhibitTitle: 'El requerimiento llegó dos meses después del aviso' }));
    }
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
  ok('inicial: lista de notas con título y página', (await page.$$eval('ol.notes:not(.pruebas) li button', b => b.map(x => x.textContent))).join('|') === 'Oficio de requerimiento · anexo 1, p. 1.|Resolución · anexo 3, p. 2.');
  ok('inicial: sin cronología', await page.$('#pres-chronology') === null);
  ok('rubro: un caso sin datos de juzgado no muestra rubro', await page.evaluate(() => !document.querySelector('#pres-document .doc-rubro')));
  ok('pruebas: en el caso de ejemplo salen las tres fuentes, citadas o no', await page.evaluate(() => { const items = [...document.querySelectorAll('#pres-document ol.pruebas li')].map(x => x.textContent); return items.length === 3 && items[1].includes('Acuse de recepción · anexo 2.') && items[1].includes('Todavía no se cita en el escrito.') && items[0].includes('Se relaciona con el párrafo 1.'); }));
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
  // Estilo de lectura accesible
  await page.selectOption('#pres-style', 'accesible');
  ok('accesible: letra grande sin serifa, interlineado y espaciado amplios', await page.$eval('#pres-document p.para', e => { const c = getComputedStyle(e); const size = parseFloat(c.fontSize); return size >= 18 && parseFloat(c.lineHeight) / size >= 1.5 && parseFloat(c.letterSpacing) > 0 && parseFloat(c.wordSpacing) > 0 && /Verdana|Tahoma|Arial/.test(c.fontFamily) && c.textAlign !== 'justify'; }));
  ok('accesible: separación entre párrafos de dos líneas o más', await page.$eval('#pres-document .row', e => parseFloat(getComputedStyle(e).marginBottom) >= 2 * parseFloat(getComputedStyle(e).fontSize) - 1));
  ok('accesible: papel crema y texto con contraste alto', await page.$eval('#pres-document', e => getComputedStyle(e).backgroundColor === 'rgb(251, 245, 230)' && getComputedStyle(e).color === 'rgb(31, 31, 31)'));
  ok('accesible: la nota tiene un área de clic de 24 px o más', await page.$eval('#pres-document .note-ref', e => { const r = e.getBoundingClientRect(); return r.width >= 24 && r.height >= 24; }));
  ok('accesible: la glosa va debajo del párrafo, en una sola columna', await page.evaluate(() => { const r = document.querySelector('#pres-document .row'); return r.querySelector('.row-glosas').getBoundingClientRect().top >= r.querySelector('p.para').getBoundingClientRect().bottom; }));
  ok('accesible: títulos sin mayúsculas forzadas', await page.$eval('#pres-document h4', e => getComputedStyle(e).textTransform === 'none'));

  // «Mi estilo»
  await page.click('#pres-custom summary');
  await page.$eval('#pres-c-titleColor', e => { e.value = '#7a1f5c'; e.dispatchEvent(new Event('input', { bubbles: true })); });
  ok('mi estilo: tocar un control cambia la hoja a «Mi estilo»', await page.evaluate(() => document.getElementById('pres-style').value === 'personalizado' && document.getElementById('pres-document').classList.contains('style-personalizado')));
  ok('mi estilo: cambia el color de los títulos', await page.$eval('#pres-document h3', e => getComputedStyle(e).color) === 'rgb(122, 31, 92)');
  await page.selectOption('#pres-c-font', 'verdana');
  await page.selectOption('#pres-c-titleFont', 'times');
  ok('mi estilo: cambia la letra del texto y la de los títulos', await page.evaluate(() => /^Verdana/.test(getComputedStyle(document.querySelector('#pres-document p.para')).fontFamily) && /Times New Roman/.test(getComputedStyle(document.querySelector('#pres-document h3')).fontFamily)));
  await page.$eval('#pres-c-size', e => { e.value = '20'; e.dispatchEvent(new Event('input', { bubbles: true })); });
  await page.$eval('#pres-c-measure', e => { e.value = '44'; e.dispatchEvent(new Event('input', { bubbles: true })); });
  ok('mi estilo: cambia el tamaño y el ancho de columna', await page.$eval('#pres-document p.para', e => getComputedStyle(e).fontSize === '20px' && e.getBoundingClientRect().width <= 44 * 20 * 0.75) && (await page.$eval('#pres-c-size-out', e => e.textContent)) === '20 px');
  await page.uncheck('#pres-c-glosas');
  ok('mi estilo: se pueden quitar las glosas', await page.$$eval('#pres-document .row-glosas', n => n.every(x => getComputedStyle(x).display === 'none')));
  await page.$eval('#pres-c-titleColor', e => { e.value = '#f4f4a0'; e.dispatchEvent(new Event('input', { bubbles: true })); });
  ok('mi estilo: avisa si el color contrasta poco', (await page.$eval('#pres-c-warning', e => e.textContent)).includes('títulos contrasta poco'));
  await page.$eval('#pres-c-titleColor', e => { e.value = '#7a1f5c'; e.dispatchEvent(new Event('input', { bubbles: true })); });
  await page.reload();
  const afterReload = await draftValue();
  ok('mi estilo: se conserva al recargar', await page.evaluate(() => { const c = JSON.parse(localStorage.getItem('drafty.miEstilo') || '{}'); return c.titleColor === '#7a1f5c' && c.font === 'verdana' && document.getElementById('pres-c-font').value === 'verdana' && document.getElementById('pres-style').value === 'editorial'; }));
  await page.click('#pres-custom summary');
  await page.click('#pres-c-reset');
  ok('mi estilo: se puede restablecer', await page.$eval('#pres-c-titleColor', e => e.value) === '#0b3a5e');
  await page.selectOption('#pres-style', 'editorial');
  await page.click('#pres-chrono-toggle');
  await page.selectOption('#pres-chrono-after', '0');
  await page.check('#pres-grid');
  ok('3: la rejilla se puede mostrar', await page.$eval('#pres-document', e => e.classList.contains('show-grid') && getComputedStyle(e).backgroundImage.includes('gradient')));
  await page.uncheck('#pres-grid');
  ok('3: la hoja tiene proporción de página carta', await page.$eval('#pres-document', e => { const r = e.getBoundingClientRect(); return r.width <= 816 && r.height >= 1056; }));
  ok('3: el borrador no cambia con la presentación', beforeChrono.includes('[[acuse-1]] Sigo escribiendo.') && (await draftValue()) === afterReload);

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

  // 6b2. Subconjunto de Markdown
  await page.$eval('#draft', e => { e.focus(); e.select(); });
  await page.keyboard.type('## Antecedentes [[acuse-1]]');
  await page.keyboard.press('Enter'); await page.keyboard.press('Enter');
  await page.keyboard.type('Texto con **negritas**, *cursivas* y 2 * 3 * 4 sin cerrar ** aquí.');
  await page.keyboard.press('Enter'); await page.keyboard.press('Enter');
  await page.keyboard.type('- Primer punto [[oficio-1]]');
  await page.keyboard.press('Enter');
  await page.keyboard.type('- Segundo punto con **énfasis**');
  await page.keyboard.press('Enter'); await page.keyboard.press('Enter');
  await page.keyboard.type('1. Uno');
  await page.keyboard.press('Enter');
  await page.keyboard.type('2. Dos <b>no es etiqueta</b>');
  ok('markdown: título con #', await page.evaluate(() => { const h = document.querySelector('#pres-document .md-h2'); return !!h && h.textContent === 'Antecedentes1' && h.getAttribute('role') === 'heading'; }));
  ok('markdown: negritas y cursivas', await page.evaluate(() => { const p = document.querySelector('#pres-document p.para'); return p.querySelector('strong').textContent === 'negritas' && p.querySelector('em').textContent === 'cursivas' && p.textContent === 'Texto con negritas, cursivas y 2 * 3 * 4 sin cerrar ** aquí.'; }), await page.$eval('#pres-document p.para', e => e.innerHTML));
  ok('markdown: lista con viñetas y cita dentro', await page.evaluate(() => { const u = document.querySelector('#pres-document ul.md-list'); return !!u && u.children.length === 2 && u.children[0].textContent === 'Primer punto2' && u.children[1].querySelector('strong').textContent === 'énfasis' && u.closest('.row').querySelector('.row-glosas').textContent.includes('2. Oficio'); }));
  ok('markdown: lista numerada, y el HTML se queda como texto', await page.evaluate(() => { const o = document.querySelector('#pres-document ol.md-list'); return !!o && o.children.length === 2 && o.children[1].textContent === 'Dos <b>no es etiqueta</b>' && o.querySelector('b') === null; }));
  ok('markdown: el borrador conserva sus marcas', (await draftValue()).startsWith('## Antecedentes [[acuse-1]]') && (await draftValue()).includes('**negritas**'));

  // 6c. Fuentes por código: origen, enlace seguro y fecha de consulta
  await page.reload();
  ok('fuente: rechaza un enlace que no es http', await page.evaluate(() => { const id = window.drafty.addSource({ title: 'Prueba', excerpt: 'x', origin: 'web', url: 'javascript:alert(1)' }); const s = document.getElementById(id); return !!s && !s.querySelector('.source-meta a') && !s.hasAttribute('data-url'); }));
  ok('fuente: el contenido se trata como texto', await page.evaluate(() => { const id = window.drafty.addSource({ title: 'Otra', excerpt: '<img src=x onerror=alert(1)> texto', origin: 'drive', url: 'https://docs.google.com/document/d/abc/edit' }); const s = document.getElementById(id); return s.querySelector('img') === null && s.querySelector('.source-excerpt').textContent.startsWith('<img') && s.querySelector('.source-origin').textContent === 'Google Drive' && /consultado el \d{1,2} de [a-z]+ de \d{4}/.test(s.querySelector('.source-meta').textContent); }));

  // 6d. Caso del requerimiento: documentos completos, procesados y citados desde el lector
  const cna = await browser.newPage({ viewport: { width: 1440, height: 900 } });
  cna.on('pageerror', e => errors.push(String(e)));
  await cna.goto(BASE + '?estilo=editorial&continuo=1');
  ok('caso: por defecto abre el del requerimiento, sin fuentes', await cna.evaluate(() => window.drafty.caseId === 'cna' && window.drafty.getDraft().sources.length === 0 && window.drafty.getDocuments().length === 0 && document.getElementById('draft').value.startsWith('PRIMERO. Club Deportivo Ejemplo')));
  ok('caso: título propio y caja de texto', await cna.evaluate(() => document.querySelector('#pres-document h3').textContent === 'Desahogo de requerimiento de información' && document.querySelectorAll('#pres-document .caja').length === 1 && document.getElementById('pres-chrono-toggle').disabled));
  ok('caso: cifras destacadas con su explicación', await cna.evaluate(() => { const c = document.querySelectorAll('#pres-document .cifra'); return c.length === 2 && c[0].querySelector('.cifra-numero').textContent === '10' && c[1].querySelector('.cifra-numero').textContent === '10 días' && c[1].querySelector('.cifra-texto').textContent === 'hábiles tiene el club para responder' && parseFloat(getComputedStyle(c[0].querySelector('.cifra-numero')).fontSize) >= 2.4 * parseFloat(getComputedStyle(c[0]).fontSize); }));
  ok('editorial: titular grande con serifa y glosa discreta', await cna.evaluate(() => { const h = getComputedStyle(document.querySelector('#pres-document h3')); const p = getComputedStyle(document.querySelector('#pres-document p.para')); return parseFloat(h.fontSize) >= 2.5 * parseFloat(p.fontSize) && /Georgia/.test(h.fontFamily) && parseFloat(p.lineHeight) / parseFloat(p.fontSize) >= 1.6; }));
  await cna.fill('#pres-title', 'Respuesta del club');
  ok('caso: el título se puede cambiar', await cna.$eval('#pres-document h3', e => e.textContent) === 'Respuesta del club');

  // Documento de la computadora: un Word completo
  mode = 'procesar-off';
  await cna.click('#ed-add summary');
  await cna.selectOption('#ed-add-origin', 'computadora');
  ok('documento: «Mi computadora» pide archivo, no enlace ni texto', await cna.evaluate(() => !document.getElementById('ed-add-file-label').hidden && document.getElementById('ed-add-url-label').hidden && document.getElementById('ed-add-text-label').hidden));
  ok('documento: el formulario no pide página ni fragmento', await cna.evaluate(() => !document.getElementById('ed-add-page') && !document.getElementById('ed-add-excerpt')));
  await cna.setInputFiles('#ed-add-file', DOCX);
  await cna.waitForFunction(() => /leído|No se pudo/.test(document.getElementById('ed-add-status').textContent));
  ok('Word: toma el título del nombre del archivo', await cna.$eval('#ed-add-title', e => e.value) === 'requerimiento-simulado');
  await cna.fill('#ed-add-title', 'Requerimiento de información');
  await cna.click('#ed-add-form button[type=submit]');
  await cna.waitForFunction(() => window.drafty.getDocuments().length === 1 && window.drafty.getDocuments()[0].summarySource !== 'pendiente');
  const wordDoc = (await cna.evaluate(() => window.drafty.getDocuments()))[0];
  ok('Word: se procesa entero, con páginas y fecha', wordDoc.id === 'doc-requerimiento-de-inf-1' && wordDoc.pages === 1 && wordDoc.date === '17 de noviembre de 2026' && wordDoc.origin === 'computadora', wordDoc);
  ok('Word: sin agente, el resumen es el inicio del documento', wordDoc.summarySource === 'local' && wordDoc.summary.length > 40, wordDoc);
  ok('Word: la tarjeta muestra extensión, fecha y archivo', await cna.$eval('#' + wordDoc.id, e => /1 página \(estimado\) · \d+ palabras/.test(e.textContent) && e.textContent.includes('Fecha del documento: 17 de noviembre de 2026') && e.textContent.includes('requerimiento-simulado.docx · cargado el') && e.querySelector('.source-origin').textContent === 'Mi computadora'));
  await cna.click('#' + wordDoc.id + ' .doc-open');
  ok('lector: abre el documento completo, con sus diez preguntas', await cna.evaluate(() => { const d = document.getElementById('ed-reader'); const t = d.textContent; return d.open && t.includes('1. Describa la estructura corporativa') && t.includes('10. Señale los obstáculos') && t.includes('diez días hábiles') && document.querySelectorAll('.reader-page').length === 1; }));
  await cna.click('#ed-reader-cite');
  ok('lector: sin selección no cita', (await cna.$eval('#ed-reader-status', e => e.textContent)).includes('selecciona') && await cna.evaluate(() => window.drafty.getDraft().sources.length === 0));
  const firstEnd = (await cna.$eval('#draft', e => e.value)).indexOf('que le fue notificado.') + 'que le fue notificado.'.length;
  await cna.$eval('#draft', (e, p) => e.setSelectionRange(p, p), firstEnd);
  const pick = phrase => cna.evaluate(phrase => { const node = [...document.querySelector('.reader-page').childNodes].find(n => n.nodeType === 3 && n.textContent.includes(phrase)); const start = node.textContent.indexOf(phrase); const range = document.createRange(); range.setStart(node, start); range.setEnd(node, start + phrase.length); const sel = window.getSelection(); sel.removeAllRanges(); sel.addRange(range); }, phrase);
  await pick('Describa el procedimiento y los requisitos para ascender a la división inmediata superior.');
  await cna.click('#ed-reader-cite');
  ok('lector: la selección se vuelve fuente, con página calculada', await cna.evaluate(() => { const s = window.drafty.getDraft().sources; return s.length === 1 && s[0].id === 'requerimiento-de-informa-1' && s[0].page === 1 && s[0].excerpt === 'Describa el procedimiento y los requisitos para ascender a la división inmediata superior.' && s[0].origin === 'computadora' && !document.getElementById('ed-reader').open; }), await cna.evaluate(() => window.drafty.getDraft().sources));
  ok('lector: la cita cae en el cursor del borrador', await cna.evaluate(() => { const d = document.getElementById('draft'); return d.value.includes('que le fue notificado.[[requerimiento-de-informa-1]]') && document.activeElement === d; }));
  ok('lector: el pasaje queda debajo de su documento', await cna.evaluate(() => { const f = document.getElementById('requerimiento-de-informa-1'); return f.classList.contains('is-fragment') && f.previousElementSibling.id === 'doc-requerimiento-de-inf-1'; }));
  ok('caso: aparece la glosa del pasaje citado', await cna.evaluate(() => { const g = document.querySelector('#pres-document .row .row-glosas'); return !!g && g.textContent.includes('1. Requerimiento de información, p. 1') && g.textContent.includes('Describa el procedimiento'); }));

  // Documento de internet: texto completo pegado, con dos páginas y el agente en marcha
  mode = 'procesar-on';
  const longText = 'AVISO de inicio de la investigación de prueba, publicado el 14 de septiembre de 2026.\n' + Array.from({ length: 40 }, (_, i) => 'Párrafo ' + (i + 1) + ' del aviso de prueba, con texto suficiente para ocupar varias líneas de la página y forzar un salto.').join('\n') + '\nFRASE FINAL que vive en la segunda página.';
  await cna.click('#ed-add summary');
  await cna.selectOption('#ed-add-origin', 'web');
  await cna.fill('#ed-add-title', 'Aviso de inicio');
  await cna.fill('#ed-add-url', 'javascript:alert(1)');
  await cna.fill('#ed-add-text', longText);
  await cna.click('#ed-add-form button[type=submit]');
  ok('documento: rechaza un enlace que no es http', (await cna.$eval('#ed-add-status', e => e.textContent)).includes('http') && await cna.evaluate(() => window.drafty.getDocuments().length === 1));
  await cna.fill('#ed-add-url', 'https://example.org/aviso');
  await cna.click('#ed-add-form button[type=submit]');
  await cna.waitForFunction(() => window.drafty.getDocuments().length === 2 && window.drafty.getDocuments()[1].summarySource !== 'pendiente');
  const webDoc = (await cna.evaluate(() => window.drafty.getDocuments()))[1];
  ok('internet: cuenta las páginas y encuentra la fecha', webDoc.pages === 2 && webDoc.origin === 'web' && webDoc.url === 'https://example.org/aviso', webDoc);
  ok('agente: su resumen y su fecha sustituyen a los calculados', webDoc.summarySource === 'agente' && webDoc.summary === 'Resumen de prueba del agente.' && webDoc.date === '14 de septiembre de 2026' && lastProcess && lastProcess.title === 'Aviso de inicio' && lastProcess.text.startsWith('AVISO de inicio'), [webDoc, lastProcess && Object.keys(lastProcess)]);
  ok('agente: la tarjeta lo rotula como resumen del agente', await cna.$eval('#' + webDoc.id + ' .doc-summary-label', e => e.textContent) === 'Resumen del agente');
  await cna.click('#' + webDoc.id + ' .doc-open');
  await cna.$eval('#draft', e => e.setSelectionRange(e.value.length, e.value.length));
  await cna.evaluate(() => { const page = document.querySelectorAll('.reader-page')[1]; const node = [...page.childNodes].find(n => n.nodeType === 3 && n.textContent.includes('FRASE FINAL')); const start = node.textContent.indexOf('FRASE FINAL'); const range = document.createRange(); range.setStart(node, start); range.setEnd(node, node.textContent.length); const sel = window.getSelection(); sel.removeAllRanges(); sel.addRange(range); });
  await cna.click('#ed-reader-cite');
  ok('lector: un pasaje de la segunda página se cita como p. 2', await cna.evaluate(() => { const s = window.drafty.getDraft().sources.find(x => x.id === 'aviso-de-inicio-1'); return !!s && s.page === 2 && s.excerpt === 'FRASE FINAL que vive en la segunda página.' && s.url === 'https://example.org/aviso'; }), await cna.evaluate(() => window.drafty.getDraft().sources.map(s => [s.id, s.page])));
  ok('caso: la lista final muestra origen, enlace y fecha de consulta', /^Internet · https:\/\/example\.org\/aviso · consultado el \d{1,2} de [a-z]+ de \d{4}$/.test((await cna.$$eval('ol.notes .note-origin', n => n.map(x => x.textContent))).pop()));
  await cna.click('#pres-chrono-toggle');
  ok('caso: la cronología sale de los documentos, en orden de fecha', (await cna.$$eval('#pres-chronology tbody tr', r => r.map(x => x.cells[0].textContent + '|' + x.cells[1].textContent))).join(' / ') === '14 de septiembre de 2026|Aviso de inicio / 17 de noviembre de 2026|Requerimiento de información');
  await cna.click('#pres-chronology tbody tr:last-child button');
  ok('cuadro: línea de tiempo con un punto por hecho, colocado según su fecha', await cna.evaluate(() => { const svg = document.querySelector('#pres-chronology svg.linea-tiempo'); const c = [...svg.querySelectorAll('circle')]; return c.length === 2 && Number(c[0].getAttribute('cx')) < Number(c[1].getAttribute('cx')) && svg.getAttribute('aria-label').includes('14 de septiembre de 2026, Aviso de inicio') && [...svg.querySelectorAll('.lt-fecha')].map(t => t.textContent).join('|') === '14 de septiembre de 2026|17 de noviembre de 2026'; }));
  ok('caso: la fila de la cronología lleva al documento', await cna.evaluate(() => document.activeElement.id === 'doc-requerimiento-de-inf-1'));
  ok('caso: la hoja contiene todo su contenido', await cna.evaluate(() => { const sheet = document.getElementById('pres-document').getBoundingClientRect(); const last = document.querySelector('#pres-document ol.notes').getBoundingClientRect(); return last.bottom <= sheet.bottom; }));
  ok('pruebas: lista todas las fuentes al final, con el párrafo que las cita', await cna.evaluate(() => { const items = [...document.querySelectorAll('#pres-document ol.pruebas li')]; return items.length === 2 && items[0].textContent.includes('Requerimiento de información.') && items[0].textContent.includes('Mi computadora · 17 de noviembre de 2026 · 1 página') && items[0].textContent.includes('Se relaciona con el párrafo 1.') && items[1].textContent.includes('Aviso de inicio.') && items[1].textContent.includes('https://example.org/aviso') && [...document.querySelectorAll('.doc-index-label')].some(x => x.textContent === 'Pruebas'); }), await cna.$$eval('#pres-document ol.pruebas li', n => n.map(x => x.textContent)));
  await cna.click('#pres-document ol.pruebas li:last-child .prueba-quitar');
  ok('pruebas: se edita quitando', await cna.evaluate(() => document.querySelectorAll('#pres-document ol.pruebas li').length === 1 && document.querySelector('.pruebas-restaurar').textContent === 'Restaurar las 1 que quité' && window.drafty.getDocuments().length === 2));
  await cna.click('.pruebas-restaurar');
  ok('pruebas: se pueden restaurar', await cna.evaluate(() => document.querySelectorAll('#pres-document ol.pruebas li').length === 2));
  await cna.screenshot({ path: path.join(OUT, 'web-caso.png') });
  await cna.click('.doc-open');
  await cna.screenshot({ path: path.join(OUT, 'web-lector.png') });
  await cna.click('#ed-reader-close');
  await cna.selectOption('#ed-case', 'ejemplo');
  await cna.waitForFunction(() => window.drafty && window.drafty.caseId === 'ejemplo');
  ok('caso: el selector cambia al ejemplo del oficio', (await cna.$$('.source')).length === 3);
  await cna.close();
  mode = 'valid';

  // 6e. Estilo de la casa: predeterminado, con índice automático, columnas y espacio para imágenes
  const casa = await browser.newPage({ viewport: { width: 1500, height: 1000 } });
  casa.on('pageerror', e => errors.push(String(e)));
  await casa.goto(BASE);
  ok('casa: es el estilo predeterminado', await casa.evaluate(() => document.getElementById('pres-style').value === 'casa' && document.getElementById('pres-document').classList.contains('style-casa')));
  await casa.$eval('#draft', e => { e.focus(); e.setSelectionRange(e.value.length, e.value.length); });
  await casa.keyboard.press('Enter'); await casa.keyboard.press('Enter');
  await casa.keyboard.type('## Documentos que se acompañan');
  await casa.keyboard.press('Enter'); await casa.keyboard.press('Enter');
  await casa.keyboard.type('![Organigrama del club]');
  ok('casa: el índice se crea solo con la sección y los títulos', (await casa.$$eval('.doc-index-label', n => n.map(x => x.textContent))).join(' | ') === 'Respuesta | Documentos que se acompañan' && await casa.$eval('.doc-index', e => getComputedStyle(e).display !== 'none'));
  await casa.click('.doc-index-item:last-child .doc-index-link');
  ok('casa: el índice lleva a su apartado', await casa.evaluate(() => document.activeElement.textContent === 'Documentos que se acompañan'));
  ok('casa: titular con serifa en negrita y texto fino sin serifa', await casa.evaluate(() => { const h = getComputedStyle(document.querySelector('#pres-document h3')); const p = getComputedStyle(document.querySelector('#pres-document p.para')); return Number(h.fontWeight) >= 700 && /Georgia/.test(h.fontFamily) && parseFloat(h.fontSize) >= 3 * parseFloat(p.fontSize) && Number(p.fontWeight) <= 300 && /Helvetica|Arial/.test(p.fontFamily); }));
  ok('páginas: el contenido se reparte en páginas carta y nada queda recortado', await casa.evaluate(() => { const l = [...document.querySelectorAll('#pres-document .lamina')]; const p = document.querySelector('#pres-document p.para'); return l.length >= 2 && p.getBoundingClientRect().width <= 54 * 14 * 0.62 && l.filter(x => !x.classList.contains('is-larga')).every(x => Math.abs(x.clientWidth / x.clientHeight - 8.5 / 11) < 0.02 && x.scrollHeight <= x.clientHeight + 1) && [...document.querySelectorAll('#pres-document .row')].every(r => { const lam = r.closest('.lamina'); const box = lam.getBoundingClientRect(); const rr = r.getBoundingClientRect(); return lam.classList.contains('is-larga') || (rr.bottom <= box.bottom + 1 && rr.right <= box.right + 1); }); }));
  ok('casa: espacio para imagen con su pie', await casa.evaluate(() => { const f = document.querySelector('#pres-document figure.imagen'); return !!f && f.querySelector('figcaption').textContent === 'Organigrama del club' && f.querySelector('.imagen-marco').getBoundingClientRect().height > 80; }));
  ok('casa: portada, y cada página con su pie numerado', await casa.evaluate(() => { const pies = [...document.querySelectorAll('#pres-document .lamina-pie')].map(x => x.textContent); return getComputedStyle(document.querySelector('.doc-cover')).display === 'block' && pies.length >= 2 && pies[0] === 'Drafty · Desahogo de requerimiento de información · 1 de ' + pies.length && pies[pies.length - 1].endsWith(pies.length + ' de ' + pies.length); }));
  ok('formato: carta por defecto', await casa.evaluate(() => { const d = document.getElementById('pres-document'); return d.classList.contains('format-carta') && d.classList.contains('is-paged') && d.getBoundingClientRect().width <= 816 && document.getElementById('pres-page-size').textContent.includes('215.9mm 279.4mm'); }));
  await casa.selectOption('#pres-format', 'oficio');
  ok('formato: oficio, misma anchura y páginas más altas', await casa.evaluate(() => { const d = document.getElementById('pres-document'); const l = [...d.querySelectorAll('.lamina:not(.is-larga)')]; return d.getBoundingClientRect().width <= 816 && l.length >= 1 && l.every(x => Math.abs(x.clientWidth / x.clientHeight - 216 / 340) < 0.02) && document.getElementById('pres-page-size').textContent.includes('216mm 340mm'); }));
  await casa.selectOption('#pres-format', 'presentacion');
  ok('formato: presentación 16:9, apaisada', await casa.evaluate(() => { const d = document.getElementById('pres-document'); return d.classList.contains('format-presentacion') && document.getElementById('pres-page-size').textContent.includes('338.67mm 190.5mm') && [...d.querySelectorAll('.lamina')].length >= 3 && [...d.querySelectorAll('.lamina:not(.is-larga)')].every(l => l.scrollHeight <= l.clientHeight + 1 && Math.abs(l.clientWidth / l.clientHeight - 16 / 9) < 0.03); }));
  ok('formato: en 16:9 nada se sale de su lámina y cada una lleva su pie', await casa.evaluate(() => { const l = [...document.querySelectorAll('#pres-document .lamina')]; return l.every(x => x.querySelector('.lamina-pie')) && !!l[0].querySelector('h3') && [...document.querySelectorAll('#pres-document .row')].every(r => { const lam = r.closest('.lamina'); const box = lam.getBoundingClientRect(); const rr = r.getBoundingClientRect(); return lam.classList.contains('is-larga') || (rr.bottom <= box.bottom + 1 && rr.right <= box.right + 1); }) && l[l.length - 1].querySelector('.lamina-pie').textContent.endsWith(l.length + ' de ' + l.length); }));
  await casa.selectOption('#pres-format', 'carta');
  await casa.selectOption('#pres-style', 'clasico');
  ok('casa: los demás estilos no muestran índice ni portada', await casa.evaluate(() => getComputedStyle(document.querySelector('.doc-index')).display === 'none' && getComputedStyle(document.querySelector('.doc-cover')).display === 'none'));
  await casa.selectOption('#pres-style', 'casa');
  await casa.evaluate(() => { window.drafty.addDocument({ title: 'Aviso de inicio', text: 'AVISO publicado el 14 de septiembre de 2026.', origin: 'web', url: 'https://example.org' }); });
  await casa.click('#pres-chrono-toggle');
  await casa.waitForTimeout(200);
  await (await casa.$('#pres-document')).screenshot({ path: path.join(OUT, 'web-casa.png') });
  await casa.close();

  // 6f. Director editorial: plan con rangos, revisión y texto propuesto aparte
  const dir = await browser.newPage({ viewport: { width: 1500, height: 1000 } });
  dir.on('pageerror', e => errors.push(String(e)));
  await dir.goto(BASE + '?estilo=clasico&continuo=1');
  await dir.evaluate(() => window.drafty.addDocument({ title: 'Aviso de inicio', text: 'AVISO publicado el 14 de septiembre de 2026.', origin: 'web', url: 'https://example.org' }));
  const before = await dir.$eval('#draft', e => e.value);
  mode = 'plan';
  await dir.click('#pres-suggest');
  await dir.waitForSelector('#pres-proposal:not([hidden])');
  ok('plan: se muestra para revisión, con la cita leída del borrador', await dir.evaluate(() => { const q = document.getElementById('pres-plan-quote').textContent; return !document.getElementById('pres-plan-extra').hidden && q.includes('Formato Oficio') && q.includes('«Club Deportivo Ejemplo, A.C., equipo de la segunda división»') && !document.querySelector('.is-pullquote') && document.getElementById('pres-document').classList.contains('style-clasico'); }));
  ok('plan: el título propuesto viene sin marcar', await dir.evaluate(() => !document.getElementById('pres-plan-title-label').hidden && !document.getElementById('pres-plan-title-accept').checked && document.getElementById('pres-plan-title-text').textContent.includes('texto nuevo')));
  await dir.click('#pres-proposal-apply');
  ok('plan: aplica estilo, formato, cronología y cita destacada', await dir.evaluate(() => { const d = document.getElementById('pres-document'); const q = document.querySelector('.is-pullquote'); return d.classList.contains('style-casa') && d.classList.contains('format-oficio') && document.getElementById('pres-format').value === 'oficio' && !!document.getElementById('pres-chronology') && !!q && q.textContent === 'Club Deportivo Ejemplo, A.C., equipo de la segunda división' && q.querySelector('.acento').textContent === 'Club Deportivo Ejemplo'; }));
  ok('plan: cifra tomada de la fuente, con su frase y su documento; las inválidas se descartan', await dir.evaluate(() => { const c = document.querySelectorAll('.is-agent-stats .cifra'); return c.length === 1 && c[0].querySelector('.cifra-numero').textContent === '14 de septiembre' && c[0].querySelector('.cifra-texto').textContent === '«AVISO publicado el 14 de septiembre de 2026.»' && c[0].querySelector('button').textContent === 'Aviso de inicio'; }));
  await dir.click('.is-agent-stats .cifra button');
  ok('plan: la cifra lleva a su documento', await dir.evaluate(() => document.activeElement.id === 'doc-aviso-de-inicio-1'));
  ok('plan: sin aceptar el título, el cuadro conserva el suyo', await dir.$eval('#pres-chronology .cuadro-title', e => e.textContent) === 'Cronología de hechos');
  ok('plan: el borrador no cambia', (await dir.$eval('#draft', e => e.value)) === before);
  await dir.click('#pres-suggest');
  await dir.waitForSelector('#pres-proposal:not([hidden])');
  await dir.check('#pres-plan-title-accept');
  await dir.click('#pres-proposal-apply');
  ok('plan: el título propuesto entra solo si se acepta', await dir.$eval('#pres-chronology .cuadro-title', e => e.textContent) === 'El requerimiento llegó dos meses después del aviso');
  await dir.$eval('#draft', e => { e.focus(); e.setSelectionRange(10, 10); });
  await dir.keyboard.type('X');
  ok('plan: si el párrafo cambia, la cita destacada se retira', await dir.evaluate(() => !document.querySelector('.is-pullquote')));
  mode = 'plan-malo';
  await dir.click('#pres-suggest');
  await dir.waitForFunction(() => !document.getElementById('pres-suggest').disabled);
  ok('plan: un rango fuera del párrafo se rechaza entero', (await dir.$eval('#pres-status', e => e.textContent)).includes('respuesta no válida') && await dir.$eval('#pres-proposal', e => e.hidden));
  await dir.close();
  mode = 'valid';

  // 6g. Gráfica de barras propuesta por el director editorial
  const bars = await browser.newPage({ viewport: { width: 1500, height: 1400 } });
  bars.on('pageerror', e => errors.push(String(e)));
  await bars.goto(BASE + '?caso=adeudo&continuo=1');
  ok('barras: caso con cantidades', await bars.evaluate(() => window.drafty.caseId === 'adeudo' && document.getElementById('draft').value.includes('$1,250,000.00') && document.querySelector('#pres-document h3').textContent === 'Demanda oral mercantil'));
  const barsDraft = await bars.$eval('#draft', e => e.value);
  mode = 'plan-barras';
  await bars.click('#pres-suggest');
  await bars.waitForSelector('#pres-proposal:not([hidden])');
  ok('barras: la propuesta describe la gráfica con las cantidades del borrador', (await bars.$eval('#pres-plan-quote', e => e.textContent)).includes('Gráfica de barras con «$1,250,000.00» (adeuda a mi representada) frente a «$310,000.00» (mi representada le debe).') && await bars.evaluate(() => !document.getElementById('pres-chart')));
  await bars.click('#pres-proposal-apply');
  ok('barras: dos barras proporcionales a sus cantidades; la inválida se descarta', await bars.evaluate(() => { const r = [...document.querySelectorAll('#pres-chart rect')].map(x => Number(x.getAttribute('width'))); return r.length === 2 && Math.abs(r[1] / r[0] - 310000 / 1250000) < 0.001; }));
  ok('barras: rótulos y cantidades literales, y la diferencia calculada por el código', await bars.evaluate(() => { const f = document.getElementById('pres-chart'); return [...f.querySelectorAll('.gb-rotulo')].map(t => t.textContent).join('|') === 'adeuda a mi representada|mi representada le debe' && [...f.querySelectorAll('.gb-cantidad')].map(t => t.textContent).join('|') === '$1,250,000.00|$310,000.00' && f.querySelector('.cuadro-diferencia').textContent === 'Diferencia entre ambas, calculada por Drafty: $940,000.00' && f.querySelector('.cuadro-label').textContent === 'Cuadro 1'; }));
  ok('barras: va tras el último párrafo que cita y entra en el índice', await bars.evaluate(() => document.getElementById('pres-chart').closest('.row').previousElementSibling.textContent.startsWith('TERCERO.') && [...document.querySelectorAll('.doc-index-label')].some(x => x.textContent === 'Comparación de cantidades')));
  ok('barras: el borrador no cambia', (await bars.$eval('#draft', e => e.value)) === barsDraft);
  await (await bars.$('#pres-document')).screenshot({ path: path.join(OUT, 'web-barras.png') });
  await bars.$eval('#draft', e => { const i = e.value.indexOf('$310,000.00'); e.focus(); e.setSelectionRange(i + 1, i + 2); });
  await bars.keyboard.type('4');
  ok('barras: si cambia una cantidad, la gráfica se retira', await bars.evaluate(() => !document.getElementById('pres-chart')));
  await bars.reload();
  mode = 'plan';
  await bars.click('#pres-suggest');
  await bars.waitForSelector('#pres-proposal:not([hidden])');
  ok('barras: si el agente no la propone, Drafty la detecta en el borrador', (await bars.$eval('#pres-plan-quote', e => e.textContent)).includes('Gráfica de barras, detectada por Drafty en el borrador, con «$1,250,000.00» (adeuda a mi representada) frente a «$310,000.00» (mi representada le debe).'), await bars.$eval('#pres-plan-quote', e => e.textContent));
  await bars.click('#pres-proposal-apply');
  ok('barras: la diferencia calculada se coteja con el saldo del escrito', (await bars.$eval('#pres-chart .cuadro-diferencia', e => e.textContent)) === 'Diferencia entre ambas, calculada por Drafty: $940,000.00. Coincide con el saldo que afirma el párrafo 3.' && (await bars.$$('#pres-chart rect')).length === 2);
  await bars.$eval('#draft', e => { e.focus(); e.select(); });
  await bars.keyboard.type('Los honorarios pactados son de USD 3,000.00 mensuales. La demandada se obligó a pagar USD 3,000.00 cada mes.');
  await bars.keyboard.press('Enter'); await bars.keyboard.press('Enter');
  await bars.keyboard.type('Se reclama el pago de USD 12,000.00 más el impuesto, es decir, USD 13,920.00.');
  await bars.click('#pres-suggest');
  await bars.waitForSelector('#pres-proposal:not([hidden])');
  await bars.click('#pres-proposal-apply');
  ok('barras: detecta cantidades en dólares y no repite la misma cifra', (await bars.$$eval('#pres-chart .gb-cantidad', n => n.map(x => x.textContent))).join('|') === 'USD 3,000.00|USD 12,000.00|USD 13,920.00', await bars.$$eval('#pres-chart .gb-cantidad', n => n.map(x => x.textContent)));
  await bars.close();
  mode = 'valid';

  // 6h. Escrito en blanco: se pega un escrito propio, con sus títulos
  const libre = await browser.newPage({ viewport: { width: 1500, height: 1200 } });
  libre.on('pageerror', e => errors.push(String(e)));
  await libre.goto(BASE + '?caso=libre');
  ok('libre: abre sin borrador, sin fuentes y sin leyenda de caso ficticio', await libre.evaluate(() => window.drafty.caseId === 'libre' && document.getElementById('draft').value === '' && window.drafty.getDraft().sources.length === 0 && !document.querySelector('#pres-document .sheet-sub') && document.querySelector('#pres-document h3').textContent === 'Demanda oral mercantil'));
  ok('rubro: el escrito en blanco propone juzgado y vía, y se ve en la primera página', await libre.evaluate(() => { const r = document.querySelector('#pres-document .lamina .doc-rubro'); return !!r && r.querySelector('.rubro-juzgado').textContent === 'C. Juez de Distrito en Materia Mercantil en la Ciudad de México, en turno' && r.querySelector('.rubro-datos').textContent === 'JuicioOral mercantil' && r.closest('.lamina').classList.contains('lamina-portada'); }));
  await libre.click('#pres-header summary');
  await libre.fill('#pres-h-actor', 'Persona Actora');
  await libre.fill('#pres-h-defendant', 'Sociedad Demandada, S. de R.L. de C.V.');
  await libre.fill('#pres-h-file', '123/2026');
  ok('rubro: partes y expediente entran al escribirlos', (await libre.$eval('#pres-document .rubro-datos', e => e.textContent)) === 'JuicioOral mercantilExpediente123/2026ActorPersona ActoraDemandadaSociedad Demandada, S. de R.L. de C.V.');
  await libre.fill('#pres-h-court', 'C. Juez Primero de lo Mercantil');
  ok('rubro: el juzgado se puede cambiar', (await libre.$eval('#pres-document .rubro-juzgado', e => e.textContent)) === 'C. Juez Primero de lo Mercantil');
  await libre.click('#pres-header summary');
  await libre.click('#draft');
  await libre.keyboard.type('## Resumen');
  await libre.keyboard.press('Enter'); await libre.keyboard.press('Enter');
  await libre.keyboard.type('Presté servicios de consultoría. Los honorarios pactados son de USD 3,000.00 mensuales.');
  await libre.keyboard.press('Enter'); await libre.keyboard.press('Enter');
  await libre.keyboard.type('HECHOS');
  await libre.keyboard.press('Enter'); await libre.keyboard.press('Enter');
  await libre.keyboard.type('Noveno. Emití los comprobantes de junio a septiembre.');
  await libre.keyboard.press('Enter'); await libre.keyboard.press('Enter');
  await libre.keyboard.type('## Derecho');
  ok('libre: los títulos del escrito forman el índice, también los escritos en mayúsculas', (await libre.$$eval('.doc-index-label', n => n.map(x => x.textContent))).join(' | ') === 'Resumen | HECHOS | Derecho', await libre.$$eval('.doc-index-label', n => n.map(x => x.textContent)));
  ok('libre: no se antepone un rótulo de sección ajeno', await libre.evaluate(() => !document.querySelector('#pres-document .lamina > h4, #pres-document .doc-body > h4')));
  // Glosas automáticas, pendientes y cronología sacadas del propio escrito
  await libre.$eval('#draft', e => { e.focus(); e.select(); });
  await libre.keyboard.type('## Hechos');
  await libre.keyboard.press('Enter'); await libre.keyboard.press('Enter');
  await libre.keyboard.type('**Primero. **El 2 de mayo de 2024 se firmó el contrato. La cláusula 11 permite terminarlo con aviso (Anexo B).');
  await libre.keyboard.press('Enter'); await libre.keyboard.press('Enter');
  await libre.keyboard.type('Procede la vía oral porque el artículo 1390 Bis del Código de Comercio la prevé, y el daño se estima en [•] conforme a la jurisprudencia 1a./J. 123/2025 (11a.).');
  await libre.keyboard.press('Enter'); await libre.keyboard.press('Enter');
  await libre.keyboard.type('El 15 de octubre de 2026 se pidió de nuevo el pago.');
  ok('glosa automática: artículos, criterios, cláusulas y anexos que cita cada párrafo', JSON.stringify(await libre.$$eval('#pres-document .glosa-ref', n => n.map(x => [...x.children].map(c => c.textContent).join('/')))) === JSON.stringify(['Contrato/cláusula 11/Anexo B', 'Fundamento/artículo 1390 Bis del Código de Comercio', 'Criterio/jurisprudencia 1a./J. 123/2025 (11a.)']), await libre.$$eval('#pres-document .glosa-ref', n => n.map(x => [...x.children].map(c => c.textContent).join('/'))));
  ok('pendientes: las notas entre corchetes se resaltan', (await libre.$$eval('#pres-document mark.pendiente', n => n.map(x => x.textContent))).join() === '[•]');
  await libre.click('#pres-chrono-toggle');
  ok('cronología: se arma con las fechas que narra el escrito', (await libre.$$eval('#pres-chronology tbody tr', r => r.map(x => x.cells[0].textContent + '|' + x.cells[2].textContent))).join(' / ') === '2 de mayo de 2024|Narrado en el párrafo 1 / 15 de octubre de 2026|Narrado en el párrafo 3');
  await libre.click('#pres-chrono-toggle');
  await libre.$eval('#draft', e => { e.focus(); e.select(); });
  await libre.keyboard.press('Backspace');

  // PDF desde la computadora: se adjunta, se cuentan sus páginas y se cita pegando el pasaje
  const pdfPath = path.join(OUT, 'adjunto.pdf');
  await page.pdf({ path: pdfPath, format: 'A4' });
  await libre.click('#ed-add summary');
  await libre.selectOption('#ed-add-origin', 'computadora');
  await libre.setInputFiles('#ed-add-file', pdfPath);
  await libre.waitForFunction(() => /PDF leído|No se pudo/.test(document.getElementById('ed-add-status').textContent));
  ok('PDF: se acepta y se cuentan sus páginas', /PDF leído: \d+ página/.test(await libre.$eval('#ed-add-status', e => e.textContent)) && (await libre.$eval('#ed-add-title', e => e.value)) === 'adjunto', await libre.$eval('#ed-add-status', e => e.textContent));
  await libre.fill('#ed-add-title', 'Contrato de consultoría');
  await libre.click('#ed-add-form button[type=submit]');
  ok('PDF: queda como documento, con su extensión', await libre.evaluate(() => { const d = window.drafty.getDocuments(); const card = document.getElementById(d[0].id); return d.length === 1 && d[0].pages >= 1 && d[0].summarySource === 'pdf' && card.textContent.includes('Documento PDF') && card.textContent.includes('adjunto.pdf'); }));
  await libre.$eval('#draft', e => { e.focus(); e.setSelectionRange(e.value.length, e.value.length); });
  await libre.click('.doc-open');
  ok('PDF: el lector muestra el PDF y pide pasaje y página', await libre.evaluate(() => { const f = document.querySelector('#ed-reader iframe.reader-pdf'); return !!f && f.src.startsWith('blob:') && !!document.getElementById('ed-reader-passage') && document.getElementById('ed-reader-cite').textContent === 'Citar pasaje'; }));
  await libre.click('#ed-reader-cite');
  ok('PDF: sin pasaje no cita', (await libre.$eval('#ed-reader-status', e => e.textContent)).includes('Pega primero') && await libre.evaluate(() => window.drafty.getDraft().sources.length === 0));
  await libre.fill('#ed-reader-passage', 'A - Honorarios: US$ 3,000.00 mensuales.');
  await libre.fill('#ed-reader-page', '1');
  await libre.click('#ed-reader-cite');
  ok('PDF: el pasaje pegado se vuelve fuente y se cita en el cursor', await libre.evaluate(() => { const s = window.drafty.getDraft().sources; return s.length === 1 && s[0].excerpt === 'A - Honorarios: US$ 3,000.00 mensuales.' && s[0].page === 1 && s[0].origin === 'computadora' && document.getElementById('draft').value.endsWith('[[' + s[0].id + ']]') && !document.getElementById('ed-reader').open; }));
  await libre.close();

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
  ok('8: petición con las claves del contrato', JSON.stringify(Object.keys(lastRequest)) === '["text","sourceIds","styles","paragraphCount","paragraphs","formats","documents"]' && lastRequest.paragraphs.length === 3 && lastRequest.paragraphCount === 3 && lastRequest.text === start && JSON.stringify(lastRequest.styles) === '["casa","editorial","maximalista","clasico","arial","rejilla2026","accesible"]', lastRequest);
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
