// Fuentes de la tele. Se cargan desde un archivo del iPad, se guardan ahí (IndexedDB) y viajan
// a la tele por la misma conexión del juego. No van en el repositorio porque es público y
// muchas licencias no permiten publicar el archivo. Mientras no se carguen, se usan dos libres parecidas (web/fonts).
(function () {
  'use strict';
  // Los nombres de familia coinciden con los de style.css.
  const SLOTS = {
    titulos: { family: 'TriviaTitulos', base: 'Chango', label: 'Títulos, categorías y números' },
    texto: { family: 'TriviaTexto', base: 'Spicy Rice', label: 'Preguntas y nombres' },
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
    const dots = new Uint8Array(px.length / 4);
    let ink = 0;
    for (let i = 0; i < dots.length; i++) { dots[i] = px[i * 4 + 3]; if (dots[i] > 128) ink++; }
    return { dots, ink };
  }
  // Compara con margen: Safari puede alterar un poco los pixeles que se leen de un canvas.
  function same(a, b) {
    let diff = 0;
    for (let i = 0; i < a.dots.length; i++) if (Math.abs(a.dots[i] - b.dots[i]) > 60) diff++;
    return diff <= Math.max(2, Math.min(a.ink, b.ink) * 0.01);
  }

  // missing: caracteres que la fuente no trae.
  // skip: caracteres que sí trae pero no sirven, porque salen vacíos o con el mismo dibujo que otros
  // (algunas demos ponen un aviso de compra en lugar de los números y signos).
  function inspect(name) {
    const canvas = document.createElement('canvas');
    canvas.width = canvas.height = 80;
    const ctx = canvas.getContext('2d', { willReadFrequently: true });
    const missing = [], skip = [], groups = [];
    for (const ch of CHARS) {
      const a = draw(ctx, ch, family(name) + ', monospace');
      if (!same(a, draw(ctx, ch, family(name) + ', serif'))) { missing.push(ch); continue; }
      if (a.ink < 5) { skip.push(ch); continue; }
      const g = groups.find((x) => same(x.shape, a));
      if (g) g.chars.push(ch); else groups.push({ shape: a, chars: [ch] });
    }
    groups.forEach((g) => { if (g.chars.length >= 3) skip.push(...g.chars); });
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

  // Saca la fuente de un .zip, como los que se bajan de las páginas de fuentes. Prefiere .ttf, que suele pesar menos.
  async function unzip(data) {
    const v = new DataView(data);
    let end = data.byteLength - 22;
    while (end >= 0 && v.getUint32(end, true) !== 0x06054b50) end--;
    const files = [];
    for (let n = end < 0 ? 0 : v.getUint16(end + 10, true), p = end < 0 ? 0 : v.getUint32(end + 16, true); n > 0; n--) {
      const len = v.getUint16(p + 28, true);
      const name = new TextDecoder().decode(new Uint8Array(data, p + 46, len));
      if (/\.(ttf|otf)$/i.test(name) && !/(^|\/)(\.|__MACOSX)/.test(name)) {
        files.push({ name: name.split('/').pop(), method: v.getUint16(p + 10, true), size: v.getUint32(p + 20, true), at: v.getUint32(p + 42, true) });
      }
      p += 46 + len + v.getUint16(p + 30, true) + v.getUint16(p + 32, true);
    }
    const f = files.find((x) => /\.ttf$/i.test(x.name)) || files[0];
    if (!f) throw new Error('el .zip no trae ninguna fuente .otf o .ttf.');
    const from = f.at + 30 + v.getUint16(f.at + 26, true) + v.getUint16(f.at + 28, true);
    const raw = data.slice(from, from + f.size);
    if (f.method === 0) return { name: f.name, data: raw };
    if (!('DecompressionStream' in window)) throw new Error('este navegador no puede abrir el .zip. Descomprímelo y escoge el .otf o .ttf.');
    const stream = new Blob([raw]).stream().pipeThrough(new DecompressionStream('deflate-raw'));
    return { name: f.name, data: await new Response(stream).arrayBuffer() };
  }

  async function read(file) {
    let data = await file.arrayBuffer(), fileName = file.name;
    const sig = new Uint8Array(data.slice(0, 2));
    if (sig[0] === 0x50 && sig[1] === 0x4b) ({ name: fileName, data } = await unzip(data));
    const name = 'TriviaPrueba' + Date.now();
    const face = new FontFace(name, data);
    try { await face.load(); } catch (_) { throw new Error('no parece un archivo de fuente (.otf, .ttf, .woff o .woff2).'); }
    document.fonts.add(face);
    try { return { name: fileName.replace(/\.[^.]+$/, ''), data, id: Date.now(), ...inspect(name) }; }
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
    keep();
  }
  // Pide al navegador que no borre lo guardado (fuentes, banco y juego) para liberar espacio.
  function keep() {
    if (navigator.storage && navigator.storage.persist) navigator.storage.persist().catch(() => {});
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
