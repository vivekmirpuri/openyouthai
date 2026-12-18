// Prueba real del inicio de sesión con Microsoft (L1 → O2d): pulsa «Continuar
// con Ayuda en Acción», cierra la ventana de Microsoft sin entrar y mide cuánto
// tarda en salir O2d «Lo sentimos»; luego pulsa «‹ Volver» y comprueba que
// vuelve a /login. Sin cuentas ni contraseñas.
//
//   "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" --headless=new \
//     --remote-debugging-port=9333 --user-data-dir=/tmp/perfil-prueba \
//     --disable-popup-blocking about:blank &
//   NODE_PATH=$(npm root -g)/firebase-tools/node_modules \
//     node tool/prueba_ventana_microsoft.js 9333 https://youthaidev.web.app/login
//
// Coordenadas para una ventana de 800×666 (botón Microsoft y «‹ Volver»).
const WebSocket = require('ws');
const [puerto, url] = process.argv.slice(2);
const espera = (ms) => new Promise((r) => setTimeout(r, ms));

(async () => {
  const version = await (await fetch(`http://127.0.0.1:${puerto}/json/version`)).json();
  const ws = new WebSocket(version.webSocketDebuggerUrl);
  await new Promise((r, e) => { ws.once('open', r); ws.once('error', e); });
  let id = 0;
  const pendientes = new Map();
  const ventanas = [];
  ws.on('message', (m) => {
    const d = JSON.parse(m);
    if (d.id && pendientes.has(d.id)) { pendientes.get(d.id)(d); pendientes.delete(d.id); }
    if (d.method === 'Target.targetCreated' && d.params.targetInfo.type === 'page' && d.params.targetInfo.openerId) {
      ventanas.push(d.params.targetInfo.targetId);
    }
  });
  const enviar = (method, params = {}, sessionId) => new Promise((r) => {
    const i = ++id; pendientes.set(i, r);
    ws.send(JSON.stringify({ id: i, method, params, ...(sessionId ? { sessionId } : {}) }));
  });
  await enviar('Target.setDiscoverTargets', { discover: true });
  const { targetId } = (await enviar('Target.createTarget', { url: 'about:blank' })).result;
  const { sessionId } = (await enviar('Target.attachToTarget', { targetId, flatten: true })).result;
  const s = (m, p) => enviar(m, p, sessionId);
  const ruta = async () => (await s('Runtime.evaluate', { expression: 'location.pathname', returnByValue: true })).result.result.value;
  const clic = async (x, y) => {
    await s('Input.dispatchMouseEvent', { type: 'mouseMoved', x, y });
    for (const type of ['mousePressed', 'mouseReleased']) {
      await s('Input.dispatchMouseEvent', { type, x, y, button: 'left', clickCount: 1 });
    }
  };

  await s('Emulation.setDeviceMetricsOverride', { width: 800, height: 666, deviceScaleFactor: 1, mobile: false });
  await s('Page.navigate', { url });
  await espera(9000);
  await clic(400, 276);
  for (let i = 0; i < 40 && !ventanas.length; i++) await espera(100);
  if (!ventanas.length) throw new Error(`no se abrió la ventana de Microsoft (ruta ${await ruta()})`);
  await espera(7000);
  const t0 = Date.now();
  await enviar('Target.closeTarget', { targetId: ventanas[0] });
  let final = '';
  while (Date.now() - t0 < 12000 && !(final = await ruta()).includes('otraOrganizacion')) await espera(50);
  const segundos = (Date.now() - t0) / 1000;
  console.log(`O2d: ${final} en ${segundos.toFixed(2)} s`);
  await espera(1500);
  await clic(225, 251);
  await espera(1500);
  const tras = await ruta();
  console.log(`tras «‹ Volver»: ${tras}`);
  ws.close();
  const ok = final.includes('otraOrganizacion') && segundos < 2 && tras === '/login';
  console.log(ok ? 'OK' : 'FALLA');
  process.exit(ok ? 0 : 1);
})().catch((e) => { console.error('ERROR', e.message); process.exit(1); });
