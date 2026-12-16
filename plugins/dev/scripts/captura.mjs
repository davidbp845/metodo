#!/usr/bin/env node
// Capturas de pantalla que no comparten nada entre sesiones: cada ejecución tiene su navegador, con
// puerto de depuración libre y perfil nuevo, y su app en un puerto libre. Al terminar solo cierra
// los procesos que ha arrancado. Sin dependencias (Node ≥ 22); `--help` da las opciones.
import { spawn } from 'node:child_process';
import { existsSync, readdirSync, readFileSync, readlinkSync } from 'node:fs';
import { mkdir, mkdtemp, rm, writeFile } from 'node:fs/promises';
import { createServer } from 'node:net';
import { homedir, tmpdir } from 'node:os';
import { join, resolve } from 'node:path';
import { parseArgs } from 'node:util';

const AYUDA = `Uso: captura.mjs --salida DIR [opciones] URL
     captura.mjs --salida DIR --app 'ORDEN con {puerto}' [opciones] [RUTA]

  --salida DIR     carpeta de las imágenes (se crea); usa el scratchpad de la sesión
  --app ORDEN      arranca la app en un puerto libre, que sustituye a {puerto}, y la para al final.
                   P. ej. 'venv/bin/streamlit run app.py --server.port {puerto}'
  --anchos LISTA   anchos en px (390,1440); por debajo de 600 emula un móvil
  --alto N         alto de la ventana (900)
  --pagina         captura la página entera, no solo la ventana
  --js CÓDIGO      JavaScript que se ejecuta tras cargar (abrir un menú, pulsar un botón)
  --espera MS      pausa antes de capturar (2000)
  --nombre NOMBRE  prefijo de las imágenes (captura): NOMBRE-390.png, NOMBRE-1440.png

Imprime la ruta de cada imagen. Chromium: la variable CHROMIUM o \`chromium\` del PATH.`;

const { values: op, positionals } = parseArgs({
  allowPositionals: true,
  options: {
    salida: { type: 'string' }, app: { type: 'string' }, js: { type: 'string' },
    anchos: { type: 'string', default: '390,1440' }, alto: { type: 'string', default: '900' },
    espera: { type: 'string', default: '2000' }, nombre: { type: 'string', default: 'captura' },
    pagina: { type: 'boolean' }, help: { type: 'boolean', short: 'h' },
  },
});
if (op.help) { console.log(AYUDA); process.exit(0); }
const anchos = op.anchos.split(',').map(Number);
if (!op.salida || (!op.app && !positionals[0]) || (op.app && !op.app.includes('{puerto}'))
    || !anchos.every((a) => a > 0)) {
  console.error(AYUDA);
  process.exit(2);
}

const dormir = (ms) => new Promise((r) => setTimeout(r, ms));
const hijos = [];

// Cada hijo abre su propio grupo de procesos, para poder cerrarlo entero sin tocar otros.
function arrancar(orden, args) {
  const hijo = spawn(orden, args, { detached: true, stdio: ['ignore', 'ignore', 'pipe'] });
  hijo.errores = '';
  hijo.stderr.on('data', (d) => { hijo.errores = (hijo.errores + d).slice(-4000); });
  hijo.on('error', (e) => { hijo.errores += e.message; hijo.fallo = true; });
  hijos.push(hijo);
  return hijo;
}

function senalar(hijo, senal) {
  if (!hijo.pid) return false;
  try { process.kill(-hijo.pid, senal); return true; } catch { return false; }
}

async function cerrar() {
  for (const h of hijos) senalar(h, 'SIGTERM');
  for (let i = 0; i < 30 && hijos.some((h) => senalar(h, 0)); i++) await dormir(100);
  for (const h of hijos) senalar(h, 'SIGKILL');
}

async function hasta(que, hijo, comprobar, ms = 60000) {
  const fin = Date.now() + ms;
  while (Date.now() < fin) {
    if (hijo.fallo || hijo.exitCode !== null) break;
    const valor = await comprobar();
    if (valor) return valor;
    await dormir(200);
  }
  throw new Error(`${que}\n${hijo.errores}`.trim());
}

function puertoLibre() {
  return new Promise((ok, mal) => {
    const s = createServer().on('error', mal);
    s.listen(0, '127.0.0.1', () => { const { port } = s.address(); s.close(() => ok(port)); });
  });
}

// En Linux, comprueba que quien escucha en el puerto es del grupo de la app: entre pedir el puerto
// y arrancar, otro proceso puede haberlo ocupado, y se capturaría su app.
function escuchaPropia(puerto, grupo) {
  if (!existsSync('/proc/net/tcp')) return true;
  const hex = puerto.toString(16).toUpperCase().padStart(4, '0');
  const inodos = new Set(['/proc/net/tcp', '/proc/net/tcp6'].filter(existsSync)
    .flatMap((f) => readFileSync(f, 'utf8').split('\n').map((l) => l.trim().split(/\s+/)))
    .filter((c) => c[1]?.endsWith(`:${hex}`) && c[3] === '0A')
    .map((c) => `socket:[${c[9]}]`));
  return readdirSync('/proc').filter((p) => /^\d+$/.test(p)).some((pid) => {
    try {
      const stat = readFileSync(`/proc/${pid}/stat`, 'utf8');
      if (Number(stat.slice(stat.lastIndexOf(')') + 2).split(' ')[2]) !== grupo) return false;
      return readdirSync(`/proc/${pid}/fd`).some((fd) => {
        try { return inodos.has(readlinkSync(`/proc/${pid}/fd/${fd}`)); } catch { return false; }
      });
    } catch { return false; }
  });
}

async function abrirApp() {
  const puerto = await puertoLibre();
  const app = arrancar('/bin/sh', ['-c', op.app.replaceAll('{puerto}', puerto)]);
  // Hay servidores que escuchan en localhost solo por IPv6.
  const urls = ['127.0.0.1', '[::1]'].map((h) => new URL(positionals[0] ?? '/', `http://${h}:${puerto}`).href);
  const responde = (u) => fetch(u).then(() => u, () => null);
  const url = await hasta(`La app no responde en ${urls[0]}`, app,
    async () => await responde(urls[0]) ?? await responde(urls[1]));
  if (!escuchaPropia(puerto, app.pid)) throw new Error(`El puerto ${puerto} lo sirve otro proceso; repite`);
  return url;
}

// El Chromium de snap no ve /tmp: su perfil tiene que estar en ~/snap/chromium/common.
async function perfilNuevo() {
  const snap = join(homedir(), 'snap/chromium/common');
  return mkdtemp(join(existsSync(snap) ? snap : tmpdir(), 'captura-'));
}

async function abrirNavegador(perfil) {
  const navegador = arrancar(process.env.CHROMIUM ?? 'chromium', [
    '--headless=new', '--disable-gpu', '--hide-scrollbars', '--no-first-run',
    '--remote-debugging-port=0', `--user-data-dir=${perfil}`, 'about:blank',
  ]);
  const puerto = await hasta('Chromium no arranca', navegador, () => {
    try { return Number(readFileSync(join(perfil, 'DevToolsActivePort'), 'utf8').split('\n')[0]); } catch { return 0; }
  });
  const pestana = await hasta('Chromium no abre una pestaña', navegador, () =>
    fetch(`http://127.0.0.1:${puerto}/json/list`).then((r) => r.json())
      .then((t) => t.find((x) => x.type === 'page'), () => null));
  return conectar(pestana.webSocketDebuggerUrl);
}

async function conectar(url) {
  const ws = new WebSocket(url);
  await new Promise((ok, mal) => { ws.onopen = ok; ws.onerror = () => mal(new Error('Sin conexión CDP')); });
  const pendientes = new Map();
  let n = 0;
  ws.onmessage = ({ data }) => {
    const m = JSON.parse(data);
    const p = pendientes.get(m.id);
    if (!p) return;
    pendientes.delete(m.id);
    if (m.error) p.mal(new Error(m.error.message)); else p.ok(m.result);
  };
  ws.onclose = () => { for (const p of pendientes.values()) p.mal(new Error('El navegador se ha cerrado')); };
  return (method, params = {}) => new Promise((ok, mal) => {
    pendientes.set(++n, { ok, mal });
    ws.send(JSON.stringify({ id: n, method, params }));
  });
}

async function evaluar(cdp, expression) {
  const r = await cdp('Runtime.evaluate', { expression, awaitPromise: true, returnByValue: true });
  if (r.exceptionDetails) throw new Error(`JavaScript: ${r.exceptionDetails.exception?.description ?? r.exceptionDetails.text}`);
  return r.result.value;
}

async function capturar(cdp, url, ancho) {
  await cdp('Emulation.setDeviceMetricsOverride',
    { width: ancho, height: Number(op.alto), deviceScaleFactor: 1, mobile: ancho < 600 });
  // Pasar por about:blank hace que cada ancho cargue la página de cero, también con #ancla.
  await cdp('Page.navigate', { url: 'about:blank' });
  const nav = await cdp('Page.navigate', { url });
  if (nav.errorText) throw new Error(`${url}: ${nav.errorText}`);
  const fin = Date.now() + 30000;
  while (await evaluar(cdp, 'document.readyState') !== 'complete' && Date.now() < fin) await dormir(200);
  await dormir(Number(op.espera));
  if (op.js) { await evaluar(cdp, op.js); await dormir(Number(op.espera)); }
  if (op.pagina) {
    // Se agranda la ventana en vez de recortar el documento: hay apps (Streamlit) que hacen scroll
    // dentro de un contenedor propio, y el documento mide lo mismo que la ventana.
    const height = await evaluar(cdp, `Math.max(document.documentElement.scrollHeight,
      ...[...document.querySelectorAll('body *')]
        .filter((e) => e.scrollHeight > e.clientHeight && /auto|scroll/.test(getComputedStyle(e).overflowY))
        .map((e) => innerHeight + e.scrollHeight - e.clientHeight))`);
    await cdp('Emulation.setDeviceMetricsOverride',
      { width: ancho, height, deviceScaleFactor: 1, mobile: ancho < 600 });
    await dormir(500);
  }
  const { data } = await cdp('Page.captureScreenshot', { format: 'png' });
  const fichero = resolve(op.salida, `${op.nombre}-${ancho}.png`);
  await writeFile(fichero, Buffer.from(data, 'base64'));
  console.log(fichero);
}

let perfil;
const borrarPerfil = () => perfil && rm(perfil, { recursive: true, force: true, maxRetries: 5 });
// Los hijos van en su grupo: si no se cierran aquí, sobreviven a la sesión.
for (const senal of ['SIGINT', 'SIGTERM', 'SIGHUP']) {
  process.on(senal, async () => { await cerrar(); await borrarPerfil(); process.exit(130); });
}
try {
  await mkdir(op.salida, { recursive: true });
  const url = op.app ? await abrirApp() : positionals[0];
  perfil = await perfilNuevo();
  const cdp = await abrirNavegador(perfil);
  for (const ancho of anchos) await capturar(cdp, url, ancho);
} catch (e) {
  console.error(e.message);
  process.exitCode = 1;
} finally {
  await cerrar();
  await borrarPerfil();
}
process.exit();
