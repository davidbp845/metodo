#!/usr/bin/env node
// Baja las exportaciones de Google Ads y Search Console desde un Chromium con la sesión abierta
// y las deja ordenadas en <Carpeta>/datos/AAAA-MM-DD/ (ver la skill revisar-ads, paso 1).
// Maneja el navegador por el protocolo de depuración de Chrome (CDP): Chromium tiene que estar
// abierto con --remote-debugging-port y con una pestaña de Ads (y otra de Search Console si se
// pide). Solo lee: no toca nada de la cuenta. Sin dependencias: Node ≥ 22 (fetch y WebSocket).
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { parseArgs } from 'node:util';

const { values: op } = parseArgs({
  options: {
    carpeta: { type: 'string' },
    inicio: { type: 'string' },
    cambio: { type: 'string' },
    hasta: { type: 'string' },
    'search-console': { type: 'string' },
    landing: { type: 'string' },
    solo: { type: 'string' },
    rutas: { type: 'string' },
    puerto: { type: 'string', default: '9222' },
    descargas: { type: 'string', default: path.join(os.homedir(), 'Downloads') },
    help: { type: 'boolean', short: 'h' },
  },
});

if (op.help || !op.carpeta || !op.inicio) {
  console.log(`Uso: ads-descargas.mjs --carpeta <dir> --inicio AAAA-MM-DD [opciones]

  --carpeta DIR          la Carpeta de ## Marketing; los ficheros van a DIR/datos/<hoy>/
  --inicio AAAA-MM-DD    inicio de la campaña (rango completo)
  --cambio AAAA-MM-DD    primer día tras el último cambio: baja también desde-cambio/
  --hasta AAAA-MM-DD     fin de los rangos (por defecto, ayer)
  --search-console URL   propiedad de Search Console (p. ej. https://ejemplo.org/)
  --landing TEXTO        parte de la URL de la landing, para el export filtrado de Search Console
  --solo ads|sc          baja solo una de las dos fuentes
  --rutas R1,R2          solo esas pantallas de Ads (p. ej. /aw/campaigns), para probar
  --puerto N             puerto de depuración de Chromium (9222)
  --descargas DIR        carpeta donde Chromium guarda las descargas (~/Downloads)

Chromium se abre con: chromium --remote-debugging-port=9222 --restore-last-session`);
  process.exit(op.help ? 0 : 1);
}

const MESES = ['enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', 'agosto',
  'septiembre', 'octubre', 'noviembre', 'diciembre'];
const dia = s => { const [a, m, d] = s.split('-').map(Number); return new Date(a, m - 1, d); };
const iso = f => `${f.getFullYear()}-${String(f.getMonth() + 1).padStart(2, '0')}-${String(f.getDate()).padStart(2, '0')}`;
const dmy = f => `${String(f.getDate()).padStart(2, '0')}/${String(f.getMonth() + 1).padStart(2, '0')}/${f.getFullYear()}`;
const largo = f => `${f.getDate()} de ${MESES[f.getMonth()]} de ${f.getFullYear()}`;
const espera = ms => new Promise(r => setTimeout(r, ms));

const hoy = new Date();
const hasta = op.hasta ? dia(op.hasta) : new Date(hoy.getFullYear(), hoy.getMonth(), hoy.getDate() - 1);
const destino = path.join(op.carpeta, 'datos', iso(hoy));
const informe = { bajados: [], fallos: [] };

// ---------- CDP ----------
const base = `http://localhost:${op.puerto}`;
async function pestana(trozo) {
  let lista;
  try { lista = await (await fetch(`${base}/json/list`)).json(); }
  catch { throw new Error(`Chromium no escucha en ${base}: ábrelo con --remote-debugging-port=${op.puerto}`); }
  const t = lista.find(t => t.type === 'page' && t.url.includes(trozo));
  if (!t) throw new Error(`no hay ninguna pestaña abierta en ${trozo}`);
  const ws = new WebSocket(t.webSocketDebuggerUrl);
  let id = 0; const pend = new Map();
  ws.onmessage = e => { const m = JSON.parse(e.data); if (m.id && pend.has(m.id)) { pend.get(m.id)(m); pend.delete(m.id); } };
  await new Promise((r, x) => { ws.onopen = r; ws.onerror = x; });
  const send = (method, params = {}) => new Promise(r => { const i = ++id; pend.set(i, r); ws.send(JSON.stringify({ id: i, method, params })); });
  const evalua = async js => (await send('Runtime.evaluate', { expression: js, awaitPromise: true, returnByValue: true })).result?.result?.value;
  const clic = async (x, y) => { for (const type of ['mouseMoved', 'mousePressed', 'mouseReleased']) await send('Input.dispatchMouseEvent', { type, x, y, button: 'left', clickCount: 1 }); };
  return { url: t.url, ws, send, evalua, clic };
}

// Centro del último elemento visible cuyo texto (o aria-label) es exactamente `texto`, tras
// desplazarlo a la vista: el botón «Aplicar» del selector de fechas puede quedar por debajo.
// Se compara el texto propio del elemento (sus nodos de texto directos), no innerText: en Ads,
// innerText del botón incluye el nombre del icono («file_download Descargar»).
const BUSCA = `(t, re) => { const propio = e => [...e.childNodes].filter(n => n.nodeType === 3).map(n => n.textContent).join('').trim();
  const ok = e => { const s = propio(e); return re ? new RegExp(t).test(s) : s === t || e.getAttribute('aria-label') === t; };
  const els = [...document.querySelectorAll('*')].filter(e => e.getClientRects().length && ok(e));
  const e = els[els.length - 1]; if (!e) return null; e.scrollIntoView({ block: 'center' });
  const r = e.getBoundingClientRect(); return [r.x + r.width / 2, r.y + r.height / 2]; }`;
async function pulsa(p, texto, { re = false, tras = 1500, opcional = false } = {}) {
  for (let i = 0; i < 5; i++) {
    const xy = await p.evalua(`(${BUSCA})(${JSON.stringify(texto)}, ${re})`);
    if (xy) { await p.clic(...xy); await espera(tras); return true; }
    await espera(1000);
  }
  if (opcional) return false;
  throw new Error(`no encuentro «${texto}» en ${await p.evalua('location.pathname')}`);
}

async function navega(p, url, listo) {
  await p.send('Page.navigate', { url });
  for (let i = 0; i < 20; i++) {
    await espera(1000);
    if (await p.evalua(`document.readyState === 'complete' && (${listo})`)) { await espera(1500); return; }
  }
  throw new Error(`la página no termina de cargar: ${url}`);
}

// ---------- descargas ----------
// Una descarga nueva es un fichero de la carpeta de descargas modificado después de pulsar
// (Chromium puede reutilizar el nombre) que ya no está a medias (.crdownload).
const enCurso = f => f.endsWith('.crdownload');
const foto = () => Date.now() - 1000;
async function nuevaDescarga(desde) {
  for (let i = 0; i < 20; i++) {
    await espera(1000);
    const nombres = fs.readdirSync(op.descargas);
    if (nombres.some(enCurso)) continue;
    const nuevo = nombres.map(f => path.join(op.descargas, f))
      .find(f => { const e = fs.statSync(f); return e.isFile() && e.mtimeMs >= desde; });
    if (nuevo) return nuevo;
  }
  throw new Error('la descarga no llega');
}
function guarda(origen, carpeta, nombre = path.basename(origen)) {
  fs.mkdirSync(carpeta, { recursive: true });
  const { name, ext } = path.parse(nombre);
  let final = path.join(carpeta, nombre);
  for (let n = 1; fs.existsSync(final); n++) final = path.join(carpeta, `${name} (${n})${ext}`);
  fs.copyFileSync(origen, final); fs.unlinkSync(origen); // copia + borra: la Carpeta puede estar en otro disco
  return final;
}
// Segunda línea de un CSV de Ads: el rango. Llegan en UTF-8 o en UTF-16.
function rangoCsv(f) {
  const b = fs.readFileSync(f);
  const txt = b[0] === 0xff && b[1] === 0xfe ? b.toString('utf16le') : b.toString('utf8');
  return (txt.split(/\r?\n/)[1] || '').replace(/^﻿/, '').replace(/"/g, '').trim();
}

// ---------- Google Ads ----------
const LABEL_RANGO = String.raw`^\d+( \S+)?( de \d{4})? – \d+ \S+ de \d{4}$`;
async function fijaRango(p, desde, hastaF) {
  const objetivo = `${largo(desde)} - ${largo(hastaF)}`;
  for (let intento = 0; intento < 2; intento++) {
    await pulsa(p, LABEL_RANGO, { re: true });
    for (const [i, v] of [[0, dmy(desde)], [1, dmy(hastaF)]]) {
      const xy = await p.evalua(`(() => { const ins = [...document.querySelectorAll('input')].filter(e => e.offsetParent && /\\d{4}$/.test(e.value));
        const e = ins[${i}]; if (!e) return null; e.scrollIntoView({ block: 'center' }); const r = e.getBoundingClientRect(); return [r.x + r.width / 2, r.y + r.height / 2]; })()`);
      if (!xy) throw new Error('no encuentro las fechas del selector');
      await p.clic(...xy); await espera(300);
      await p.evalua('document.activeElement.select && document.activeElement.select()');
      await p.send('Input.insertText', { text: v });
      for (const type of ['keyDown', 'keyUp']) await p.send('Input.dispatchKeyEvent', { type, key: 'Tab', windowsVirtualKeyCode: 9 });
      await espera(400);
    }
    // «Aplicar» puede quedar por debajo de la ventana (con el aviso rojo de campaña pausada, en
    // Ubicaciones) y el selector no se desplaza: se pulsa desde la página.
    await p.evalua(`[...document.querySelectorAll('*')].filter(e => e.getClientRects().length && [...e.childNodes].some(n => n.nodeType === 3 && n.textContent.trim() === 'Aplicar')).pop()?.click()`);
    await espera(4000);
    const label = await p.evalua(`(() => { const e = [...document.querySelectorAll('*')].find(e => e.childElementCount === 0 && e.offsetParent && new RegExp(${JSON.stringify(LABEL_RANGO)}).test(e.textContent.trim())); return e && e.textContent.trim(); })()`);
    if (label && label.startsWith(String(desde.getDate()))) return objetivo;
  }
  throw new Error('el rango de fechas no se aplica');
}

async function ads() {
  const p = await pestana('ads.google.com');
  const consulta = new URL(p.url).search; // la cuenta va en los parámetros (ocid, __c...)
  const ir = ruta => navega(p, `https://ads.google.com${ruta}${consulta}`, `[...document.querySelectorAll('*')].some(e => [...e.childNodes].some(n => n.nodeType === 3 && /^Descarga(r)?$/.test(n.textContent.trim())))`);
  const inicio = dia(op.inicio);

  // [ruta, subcarpeta, desde]; desde null = sin rango (negativas)
  const tareas = [
    ['/aw/overview', '', inicio, 'tarjetas'],
    ['/aw/campaigns', '', inicio],
    ['/aw/adgroups', '', inicio],
    ['/aw/ads', '', inicio],
    ['/aw/keywords', '', inicio],
    ['/aw/keywords/searchterms', '', inicio],
    ['/aw/keywords/negative', '', null],
    ['/aw/landingpages', '', inicio],
    ['/aw/locations', '', inicio],
  ];
  if (op.cambio) for (const r of ['/aw/keywords', '/aw/keywords/searchterms']) tareas.push([r, 'desde-cambio', dia(op.cambio)]);

  const filtro = op.rutas ? op.rutas.split(',') : null;
  for (const [ruta, sub, desde, tipo] of tareas) {
    if (filtro && !filtro.includes(ruta)) continue;
    const nombre = `${ruta}${sub ? ` (${sub})` : ''}`;
    const paso = m => console.error(`[${nombre}] ${m}`);
    try {
      paso('abre');
      await ir(ruta);
      paso('rango');
      const objetivo = desde ? await fijaRango(p, desde, hasta) : null;
      paso('descarga');
      const antes = foto();
      await pulsa(p, '^Descarga(r)?$', { re: true });
      if (tipo === 'tarjetas') await pulsa(p, 'Descargar datos de tarjetas en formato csv (.zip)', { tras: 500 });
      else await pulsa(p, '.csv', { tras: 500 });
      const f = guarda(await nuevaDescarga(antes), path.join(destino, sub));
      const rango = f.endsWith('.csv') ? rangoCsv(f) : '';
      if (objetivo && f.endsWith('.csv') && rango !== objetivo) informe.fallos.push(`${nombre}: el CSV dice «${rango}», no «${objetivo}» (${f})`);
      informe.bajados.push(`${nombre} → ${path.relative(op.carpeta, f)}${rango ? ` [${rango}]` : ''}`);
    } catch (e) { informe.fallos.push(`${nombre}: ${e.message}`); }
  }
  p.ws.close();
}

// ---------- Search Console ----------
async function searchConsole() {
  const p = await pestana('search.google.com');
  const prop = encodeURIComponent(op['search-console']);
  const url = `https://search.google.com/search-console/performance/search-analytics?resource_id=${prop}&num_of_months=3&metrics=CLICKS%2CIMPRESSIONS%2CCTR%2CPOSITION`;
  const variantes = [['', url]];
  if (op.landing) variantes.push(['-landing', `${url}&page=*${encodeURIComponent(op.landing)}`]);
  for (const [sufijo, u] of variantes) {
    try {
      await navega(p, u, `/EXPORTAR/i.test(document.body.innerText)`);
      const antes = foto();
      await pulsa(p, '^EXPORTAR$', { re: true, tras: 2000 });
      await pulsa(p, 'Descargar CSV', { tras: 500 });
      const f = await nuevaDescarga(antes);
      const { name, ext } = path.parse(f);
      const g = guarda(f, path.join(destino, 'search-console'), `${name}${sufijo}${ext}`);
      informe.bajados.push(`Search Console${sufijo} → ${path.relative(op.carpeta, g)}`);
    } catch (e) { informe.fallos.push(`Search Console${sufijo}: ${e.message}`); }
  }
  p.ws.close();
}

if (op.solo !== 'sc') await ads();
if (op.solo !== 'ads' && op['search-console']) await searchConsole();

console.log(`Bajado en ${destino}:`);
for (const l of informe.bajados) console.log(`  ${l}`);
if (informe.fallos.length) {
  console.log('Fallos:');
  for (const l of informe.fallos) console.log(`  ${l}`);
}
console.log('\nNo baja: Recursos (Asociaciones), Configuración de campaña, Planificador ni indexación de Search Console. Recuerda devolver el rango de Ads al habitual.');
process.exit(informe.fallos.length ? 2 : 0);
