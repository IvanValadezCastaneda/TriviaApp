// Lee tu Excel (plantilla Banco_de_preguntas.xlsx) y lo convierte en un banco de preguntas.
(function (root) {
  'use strict';
  const norm = (t) => String(t == null ? '' : t).normalize('NFD').replace(/[̀-ͯ]/g, '').toLowerCase().trim();
  const splitList = (t) => String(t || '').split(';').map((x) => x.trim()).filter(Boolean);

  // Busca el valor de una columna por el inicio de su nombre (sin importar acentos ni mayúsculas).
  function col(row, ...starts) {
    for (const key of Object.keys(row)) {
      const k = norm(key);
      if (starts.some((s) => k.startsWith(norm(s)))) return row[key];
    }
    return '';
  }

  function kindOf(tipo) {
    const t = norm(tipo);
    if (!t || t.startsWith('abierta')) return 'open';
    if (t.startsWith('opcion')) return 'mc';
    if (t.startsWith('pista')) return 'clues';
    if (t.startsWith('imag')) return 'image';
    return 'open';
  }

  // rowsQ / rowsR: arreglos de objetos {encabezado: valor}, como los da XLSX.utils.sheet_to_json.
  function fromRows(rowsQ, rowsR) {
    const questions = [], rapids = [], skipped = [];
    rowsQ.forEach((r, i) => {
      const category = String(col(r, 'categor')).trim();
      const level = parseInt(col(r, 'nivel'), 10);
      const prompt = String(col(r, 'pregunta')).trim();
      if (!category || !(level >= 1 && level <= 5)) return;
      const kind = kindOf(col(r, 'tipo'));
      const id = String(col(r, 'id') || 'fila-' + (i + 2)).trim();
      if (kind === 'image') { skipped.push(id + ' (imagen, todavía no disponible)'); return; }
      const options = ['opcion a', 'opcion b', 'opcion c', 'opcion d'].map((k) => String(col(r, k)).trim()).filter(Boolean);
      let answer = String(col(r, 'respuesta')).trim();
      const clues = splitList(col(r, 'pistas'));
      if (kind === 'mc' && options.length) {
        // Acepta "Amazonas", "B) Amazonas" o solo "B"
        const exact = options.find((o) => norm(o) === norm(answer));
        const contained = options.find((o) => norm(answer).includes(norm(o)));
        const letter = /^[a-d]\b/i.test(answer) ? options['abcd'.indexOf(answer[0].toLowerCase())] : null;
        answer = exact || contained || letter || answer;
      }
      if (kind === 'clues' && !clues.length) { skipped.push(id + ' (pistas vacías)'); return; }
      questions.push({ id, category, level, prompt: prompt || '¿Quién soy?', kind: kind === 'mc' && options.length < 2 ? 'open' : kind,
        options, answer, clues, notes: String(col(r, 'notas')).trim() });
    });
    (rowsR || []).forEach((r, i) => {
      const category = String(col(r, 'categor')).trim();
      const answers = splitList(col(r, 'respuestas'));
      if (!category || !answers.length) return;
      rapids.push({ id: String(col(r, 'id') || 'rr-' + (i + 2)).trim(), category, prompt: String(col(r, 'pregunta')).trim(), answers, notes: String(col(r, 'notas')).trim() });
    });
    return { questions, rapids, skipped };
  }

  // Lee el archivo .xlsx con SheetJS (cargado desde la página).
  function fromWorkbook(wb, XLSX) {
    const find = (start) => wb.SheetNames.find((n) => norm(n).startsWith(start));
    const toRows = (name) => (name ? XLSX.utils.sheet_to_json(wb.Sheets[name], { defval: '' }) : []);
    return fromRows(toRows(find('pregunta') || wb.SheetNames[0]), toRows(find('ronda')));
  }

  // Resumen por categoría: cuántos niveles tiene y si hay ronda rápida.
  function summary(bank) {
    const map = new Map();
    bank.questions.forEach((q) => {
      if (!map.has(q.category)) map.set(q.category, { name: q.category, levels: new Set(), count: 0, rapids: 0 });
      const c = map.get(q.category); c.levels.add(q.level); c.count++;
    });
    bank.rapids.forEach((r) => { if (map.has(r.category)) map.get(r.category).rapids++; });
    return [...map.values()].map((c) => ({ ...c, levels: c.levels.size })).sort((a, b) => a.name.localeCompare(b.name));
  }

  const api = { fromRows, fromWorkbook, summary };
  if (typeof module !== 'undefined' && module.exports) module.exports = api; else root.TriviaBank = api;
})(typeof window !== 'undefined' ? window : globalThis);
