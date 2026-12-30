// Fuentes de la tele. Se cargan desde un archivo del iPad, se guardan ahí (IndexedDB) y viajan
// a la tele por la misma conexión del juego. No van en el repositorio porque es público y
// muchas licencias no permiten publicar el archivo.
(function () {
  'use strict';
  // Los nombres de familia coinciden con los de style.css.
  const SLOTS = {
    titulos: { family: 'TriviaTitulos', label: 'Títulos, categorías y números' },
    texto: { family: 'TriviaTexto', label: 'Preguntas y nombres' },
  };
  // Lo que se revisa en cada fuente. No lleva mayúsculas: en muchas fuentes son iguales a las minúsculas.
  const CHARS = 'abcdefghijklmnopqrstuvwxyzáéíóúñü0123456789¿?¡!()&%$+=/#*@';

  const loaded = {}; // lugar -> { name, data, skip, missing, id, face }

  // ---------- Revisión de la fuente ----------
  const family = (n) => `"${n}"`;
  function draw(ctx, ch, font) {
    ctx.clearRect(0, 0, 80, 80);
    ctx.font = '40px ' + font;
    ctx.fillText(ch, 12, 55);
    const px = ctx.getImageData(0, 0, 80, 80).data;
    let s = '', ink = false;
    for (let i = 3; i < px.length; i += 4) { const on = px[i] > 100; ink = ink || on; s += on ? 1 : 0; }
    return ink ? s : '';
  }

  // missing: caracteres que la fuente no trae.
  // skip: caracteres que sí trae pero no sirven, porque salen vacíos o con el mismo dibujo que otros
  // (algunas demos ponen un aviso de compra en lugar de los números y signos).
  function inspect(name) {
    const canvas = document.createElement('canvas');
    canvas.width = canvas.height = 80;
    const ctx = canvas.getContext('2d', { willReadFrequently: true });
    const missing = [], skip = [], seen = new Map();
    for (const ch of CHARS) {
      const a = draw(ctx, ch, family(name) + ', monospace');
      if (a !== draw(ctx, ch, family(name) + ', serif')) { missing.push(ch); continue; }
      if (!a) { skip.push(ch); continue; }
      seen.set(a, (seen.get(a) || []).concat(ch));
    }
    seen.forEach((same) => { if (same.length >= 3) skip.push(...same); });
    return { missing, skip };
  }

  // Todos los caracteres menos los que no sirven; esos los dibuja la siguiente fuente de la lista.
  function rangeWithout(skip) {
    const out = [];
    let from = 0;
    skip.map((c) => c.codePointAt(0)).sort((a, b) => a - b).forEach((c) => {
      if (c > from) out.push(`U+${from.toString(16)}-${(c - 1).toString(16)}`);
      from = c + 1;
    });
    out.push(`U+${from.toString(16)}-10ffff`);
    return out.join(', ');
  }

  // ---------- Aplicar ----------
  async function apply(slot, f) {
    // El peso 100-900 evita que el navegador engorde la letra por su cuenta.
    const face = new FontFace(SLOTS[slot].family, f.data, { weight: '100 900', unicodeRange: rangeWithout(f.skip) });
    await face.load();
    unapply(slot);
    document.fonts.add(face);
    loaded[slot] = { ...f, face };
  }
  function unapply(slot) {
    if (loaded[slot]) document.fonts.delete(loaded[slot].face);
    delete loaded[slot];
  }

  async function read(file) {
    const data = await file.arrayBuffer();
    const sig = new Uint8Array(data.slice(0, 2));
    if (sig[0] === 0x50 && sig[1] === 0x4b) throw new Error('es un .zip. Ábrelo primero en Archivos y escoge el .otf o .ttf que trae adentro.');
    const name = 'TriviaPrueba' + Date.now();
    const face = new FontFace(name, data);
    try { await face.load(); } catch (_) { throw new Error('no parece un archivo de fuente (.otf, .ttf, .woff o .woff2).'); }
    document.fonts.add(face);
    try { return { name: file.name.replace(/\.[^.]+$/, ''), data, id: Date.now(), ...inspect(name) }; }
    finally { document.fonts.delete(face); }
  }

  // ---------- Guardado en el iPad ----------
  function db(mode, run) {
    return new Promise((ok, fail) => {
      const open = indexedDB.open('trivia-fuentes', 1);
      open.onupgradeneeded = () => open.result.createObjectStore('fuentes');
      open.onerror = () => fail(open.error);
      open.onsuccess = () => {
        const tx = open.result.transaction('fuentes', mode);
        const req = run(tx.objectStore('fuentes'));
        tx.oncomplete = () => { open.result.close(); ok(req.result); };
        tx.onerror = tx.onabort = () => { open.result.close(); fail(tx.error); };
      };
    });
  }

  // ---------- Presentador ----------
  async function restore() {
    for (const slot of Object.keys(SLOTS)) {
      try { const f = await db('readonly', (s) => s.get(slot)); if (f) await apply(slot, f); } catch (_) {}
    }
  }
  async function setFile(slot, file) {
    const f = await read(file);
    await apply(slot, f);
    await db('readwrite', (s) => s.put(f, slot));
  }
  async function remove(slot) {
    unapply(slot);
    await db('readwrite', (s) => s.delete(slot));
  }

  // ---------- Mensaje para la tele ----------
  function message() {
    const fonts = {};
    Object.keys(loaded).forEach((k) => { const { name, data, skip, id } = loaded[k]; fonts[k] = { name, data, skip, id }; });
    return { type: 'fonts', fonts };
  }
  async function receive(msg) {
    for (const slot of Object.keys(SLOTS)) {
      const f = msg.fonts[slot];
      if (!f) unapply(slot);
      else if (!loaded[slot] || loaded[slot].id !== f.id) { try { await apply(slot, f); } catch (_) {} }
    }
  }

  window.TriviaFonts = { SLOTS, loaded, restore, setFile, remove, message, receive };
})();
