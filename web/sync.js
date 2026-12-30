// Conexión entre el iPad (presentador) y la tele (iPhone u otro aparato), sin servidor propio.
// Usa PeerJS (WebRTC): los datos van directo entre los dos aparatos.
// El servidor gratuito de PeerJS solo sirve para que se encuentren.
// En el mismo aparato (dos pestañas) también funciona con BroadcastChannel, útil para probar.
(function () {
  'use strict';
  const PREFIX = 'trivia-tv-v1-';
  const bc = 'BroadcastChannel' in window ? new BroadcastChannel('trivia-tele') : null;

  function randomCode() {
    const abc = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    let c = '';
    for (let i = 0; i < 5; i++) c += abc[Math.floor(Math.random() * abc.length)];
    return c;
  }

  // Presentador: escucha conexiones y manda la vista del público a todos.
  function host({ code, getView, getFonts, onStatus }) {
    const conns = new Set();
    let peer = null;
    const status = (msg, ok) => onStatus && onStatus(msg, ok, conns.size);

    function start() {
      if (typeof Peer === 'undefined') { status('Sin internet: solo funciona en este mismo aparato', false); return; }
      peer = new Peer(PREFIX + code);
      peer.on('open', () => status('Listo para conectar la tele', true));
      peer.on('connection', (c) => {
        c.on('open', () => { conns.add(c); c.send(getView()); c.send(getFonts()); status('Tele conectada', true); });
        c.on('close', () => { conns.delete(c); status(conns.size ? 'Tele conectada' : 'Tele desconectada', conns.size > 0); });
        c.on('error', () => conns.delete(c));
      });
      peer.on('disconnected', () => { status('Reconectando…', false); setTimeout(() => peer && !peer.destroyed && peer.reconnect(), 1500); });
      peer.on('error', (e) => {
        if (e.type === 'unavailable-id') status('Ese código ya está en uso. Cierra otras pestañas del presentador.', false);
        else status('Error de conexión: ' + e.type, false);
      });
    }
    start();
    if (bc) bc.onmessage = (e) => { if (e.data === 'hola') { send(getView()); bc.postMessage(getFonts()); } };

    // Manda la vista del público, o las fuentes cuando cambian.
    function send(msg) {
      conns.forEach((c) => { try { c.open && c.send(msg); } catch (_) {} });
      if (bc) bc.postMessage(msg);
    }
    return { send, count: () => conns.size };
  }

  // Tele: se conecta al presentador con el código y dibuja lo que recibe.
  function audience({ code, onView, onFonts, onStatus }) {
    let peer = null, conn = null, timer = null;
    const status = (m, ok) => onStatus && onStatus(m, ok);
    const receive = (d) => { if (d && d.type === 'fonts') onFonts(d); else if (d && d.screen) onView(d); };
    if (bc) { bc.onmessage = (e) => receive(e.data); bc.postMessage('hola'); }

    function connect() {
      clearTimeout(timer);
      if (typeof Peer === 'undefined') { status('Sin internet', false); return; }
      if (!peer || peer.destroyed) {
        peer = new Peer();
        peer.on('open', connect);
        peer.on('error', (e) => { status('Buscando al presentador… (' + e.type + ')', false); retry(); });
        peer.on('disconnected', () => { setTimeout(() => peer && !peer.destroyed && peer.reconnect(), 1500); });
        return;
      }
      if (!peer.open) return;
      conn = peer.connect(PREFIX + code, { reliable: true });
      conn.on('open', () => status('Conectada', true));
      conn.on('data', receive);
      conn.on('close', () => { status('Se perdió la conexión, reintentando…', false); retry(); });
    }
    function retry() { clearTimeout(timer); timer = setTimeout(connect, 2500); }
    connect();
  }

  window.TriviaSync = { host, audience, randomCode };
})();
