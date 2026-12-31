// Lógica del juego. No dibuja nada: solo guarda el estado y aplica las reglas del juego.
// Funciona en el navegador (window.TriviaStore) y en Node (para pruebas).
(function (root) {
  'use strict';

  const TURN_SECONDS = 30;
  const MAX_QUEUE = 5;
  const MAX_PLAYERS = 6;

  let uid = 0;
  const newId = (p) => p + Date.now().toString(36) + (uid++).toString(36) + Math.random().toString(36).slice(2, 6);

  function createStore({ game, now = () => Date.now(), onChange = () => {}, saved = null } = {}) {
    let s = saved || {
      game,
      players: [1, 2, 3].map((n) => ({ id: newId('p'), name: 'Jugador ' + n, score: 0 })),
      screen: { type: 'board' },
      usedQ: [],
      usedRapid: [],
      history: [],          // ids de preguntas usadas en cualquier juego (para no repetir)
      q: null,              // estado de la pregunta abierta
      rapid: null,          // estado de la ronda rápida
      timer: { start: null, paused: null },
    };

    const changed = () => onChange(s);

    // ---------- Ayudantes ----------
    const player = (id) => s.players.find((p) => p.id === id) || null;
    const addPoints = (id, n) => { const p = player(id); if (p) p.score += n; };
    const currentQuestion = () => {
      if (s.screen.type !== 'question') return null;
      const cat = s.game.categories[s.screen.cat];
      return { cat, q: cat.questions[s.screen.q] };
    };
    const currentPlayerId = () => {
      const q = s.q;
      if (!q || q.answeredBy || q.turn >= q.queue.length) return null;
      return q.queue[q.turn];
    };
    const rapidCurrentId = () => {
      const r = s.rapid;
      if (!r || r.winner || r.turn >= r.alive.length) return null;
      return r.alive[r.turn];
    };

    // ---------- Reloj ----------
    const remaining = () => {
      const t = s.timer;
      if (t.start == null) return t.paused == null ? TURN_SECONDS : t.paused;
      return Math.max(0, TURN_SECONDS - (now() - t.start) / 1000);
    };
    const timeIsUp = () => s.timer.start == null && s.timer.paused === 0;
    const restartTimer = () => { s.timer = { start: now(), paused: null }; };
    const stopTimer = () => { s.timer = { start: null, paused: remaining() }; };
    const clearTimer = () => { s.timer = { start: null, paused: null }; };

    // Llamar seguido (cada ~200 ms). Si se acabó el tiempo aplica la regla.
    function tick() {
      if (s.timer.start == null || remaining() > 0) return;
      s.timer = { start: null, paused: 0 };
      if (s.screen.type === 'question') {
        const cur = currentQuestion();
        // Pistas: se acabó el tiempo y nadie gana. Normal: pierde el turno y pasa el siguiente.
        if (cur.q.kind !== 'clues' && currentPlayerId()) { markWrong(); return; }
      } else if (s.screen.type === 'rapid') {
        rapidFail(); return;
      }
      changed();
    }

    // ---------- Jugadores ----------
    function addPlayer() {
      if (s.players.length >= MAX_PLAYERS) return;
      s.players.push({ id: newId('p'), name: 'Jugador ' + (s.players.length + 1), score: 0 });
      changed();
    }
    function removePlayer(id) {
      if (s.players.length <= 1) return;
      s.players = s.players.filter((p) => p.id !== id);
      changed();
    }
    function renamePlayer(id, name) { const p = player(id); if (p) { p.name = name; changed(); } }
    function adjustScore(id, d) { addPoints(id, d); changed(); }

    // ---------- Preguntas del tablero ----------
    function openQuestion(cat, qi) {
      const q = s.game.categories[cat].questions[qi];
      if (!q || s.usedQ.includes(q.id)) return;
      s.screen = { type: 'question', cat, q: qi };
      s.q = { hidden: true, queue: [], turn: 0, answerShown: false, answeredBy: null, cluesShown: 1 };
      clearTimer();
      changed();
    }
    // Toda pregunta (normal, pistas o ronda rápida) se abre oculta para que el presentador la lea primero.
    // Al mostrarla en la tele arranca el reloj y ya se puede contestar.
    const isHidden = () => { const o = s.q || s.rapid; return !!(o && o.hidden); };
    function showQuestion() {
      if (!isHidden()) return;
      (s.q || s.rapid).hidden = false;
      restartTimer(); changed();
    }
    // El presentador toca a los jugadores en el orden en que presionaron (máx. 5).
    function enqueue(id) {
      const q = s.q;
      if (!q || q.hidden || q.answeredBy || q.queue.includes(id) || q.queue.length >= MAX_QUEUE) return;
      q.queue.push(id);
      if (q.queue.length - 1 === q.turn) restartTimer();
      changed();
    }
    function clearQueue() { if (s.q) { s.q.queue = []; s.q.turn = 0; changed(); } }
    function markCorrect() {
      const id = currentPlayerId(); const cur = currentQuestion();
      if (!id || !cur) return;
      addPoints(id, cur.q.level);
      s.q.answeredBy = id; s.q.answerShown = true;
      stopTimer(); changed();
    }
    function markWrong() {
      if (!currentPlayerId()) return;
      s.q.turn += 1;
      if (s.q.turn < s.q.queue.length) restartTimer(); else stopTimer();
      changed();
    }
    // Pistas: sin fila, cualquiera grita; el presentador marca quién atinó.
    function awardClue(id) {
      const cur = currentQuestion();
      if (!cur || s.q.hidden || s.q.answeredBy) return;
      addPoints(id, cur.q.level);
      s.q.answeredBy = id; s.q.answerShown = true;
      stopTimer(); changed();
    }
    function nextClue() {
      const cur = currentQuestion(); if (!cur || s.q.hidden) return;
      s.q.cluesShown = Math.min(s.q.cluesShown + 1, cur.q.clues.length);
      changed();
    }
    function toggleAnswer() { if (s.q && !s.q.hidden) { s.q.answerShown = !s.q.answerShown; changed(); } }

    function backToBoard() {
      if (s.screen.type === 'question') {
        const cur = currentQuestion();
        if (!s.usedQ.includes(cur.q.id)) s.usedQ.push(cur.q.id);
        if (!s.history.includes(cur.q.id)) s.history.push(cur.q.id);
      } else if (s.screen.type === 'rapid') {
        if (!s.usedRapid.includes(s.screen.cat)) s.usedRapid.push(s.screen.cat);
      }
      s.screen = { type: 'board' }; s.q = null; s.rapid = null;
      clearTimer(); changed();
    }

    // ---------- Ronda rápida ----------
    // Por turnos. Repetir, pasar o quedarse sin tiempo = eliminado.
    // Puntos: 1er eliminado 0, 2do 1, ...; el ganador se lleva tantos como jugadores haya.
    function openRapid(cat) {
      if (s.players.length < 2 || s.usedRapid.includes(cat)) return;
      const r = s.game.categories[cat].rapid;
      if (!r || !r.answers.length) return;
      const ids = s.players.map((p) => p.id);
      const start = cat % ids.length;
      s.screen = { type: 'rapid', cat };
      s.rapid = { hidden: true, alive: ids.slice(start).concat(ids.slice(0, start)), turn: 0, said: [], elim: [], winner: null, count: ids.length };
      clearTimer(); changed();
    }
    function rapidSay(answer) {
      const r = s.rapid;
      if (!rapidCurrentId() || r.hidden || r.said.includes(answer)) return;
      r.said.push(answer);
      r.turn = (r.turn + 1) % r.alive.length;
      restartTimer(); changed();
    }
    function rapidFail() {
      const r = s.rapid; const id = rapidCurrentId();
      if (!id || r.hidden) return;
      const points = r.elim.length;
      addPoints(id, points);
      r.elim.push({ id, points });
      r.alive.splice(r.turn, 1);
      if (r.alive.length === 1) {
        r.winner = r.alive[0];
        addPoints(r.winner, r.count);
        stopTimer(); changed(); return;
      }
      if (r.turn >= r.alive.length) r.turn = 0;
      restartTimer(); changed();
    }

    // ---------- Juego ----------
    function resetGame() {
      s.players.forEach((p) => { p.score = 0; });
      s.usedQ = []; s.usedRapid = []; s.q = null; s.rapid = null;
      s.screen = { type: 'board' }; clearTimer(); changed();
    }
    function endGame() { clearTimer(); s.screen = { type: 'final' }; changed(); }
    function showBoard() { s.screen = { type: 'board' }; changed(); }
    function setGame(game) {
      s.game = game; s.usedQ = []; s.usedRapid = []; s.q = null; s.rapid = null;
      s.screen = { type: 'board' }; clearTimer(); changed();
    }

    // ---------- Lo que ve el público (sin respuestas ocultas) ----------
    function audienceView() {
      const t = s.timer;
      const view = {
        title: s.game.title,
        screen: s.screen.type,
        timer: { running: t.start != null, remaining: remaining(), total: TURN_SECONDS, up: timeIsUp() },
      };
      if (s.screen.type === 'board') {
        view.board = {
          cats: s.game.categories.map((c, ci) => ({
            name: c.name,
            levels: [1, 2, 3, 4, 5].map((lv) => {
              const q = c.questions.find((x) => x.level === lv);
              return { level: lv, exists: !!q, used: !q || s.usedQ.includes(q.id) };
            }),
            rapidUsed: s.usedRapid.includes(ci) || !c.rapid || !c.rapid.answers.length,
          })),
        };
      } else if (s.screen.type === 'question') {
        const { cat, q } = currentQuestion();
        const st = s.q;
        view.question = {
          cat: cat.name, level: q.level, kind: q.kind, hidden: !!st.hidden,
          prompt: q.kind === 'clues' || st.hidden ? '' : q.prompt,
          options: q.kind === 'mc' && !st.hidden ? q.options : [],
          clues: q.kind === 'clues' && !st.hidden ? q.clues.slice(0, st.cluesShown) : [],
          answer: st.answerShown ? q.answer : null,
          answeredBy: st.answeredBy ? (player(st.answeredBy) || {}).name : null,
          turn: currentPlayerId() ? player(currentPlayerId()).name : null,
        };
      } else if (s.screen.type === 'rapid') {
        const cat = s.game.categories[s.screen.cat];
        const r = s.rapid;
        view.rapid = {
          cat: cat.name, hidden: !!r.hidden, prompt: r.hidden ? '' : cat.rapid.prompt, said: r.said.slice(),
          turn: rapidCurrentId() ? player(rapidCurrentId()).name : null,
          winner: r.winner ? (player(r.winner) || {}).name : null, winnerPoints: r.count,
          players: s.players.map((p) => {
            const e = r.elim.find((x) => x.id === p.id);
            return { name: p.name, out: !!e, points: e ? e.points : null, current: p.id === rapidCurrentId() };
          }),
        };
      } else if (s.screen.type === 'final') {
        view.final = s.players.slice().sort((a, b) => b.score - a.score).map((p) => ({ name: p.name, score: p.score }));
      }
      return view;
    }

    return {
      get state() { return s; },
      TURN_SECONDS, MAX_QUEUE, MAX_PLAYERS,
      player, currentQuestion, currentPlayerId, rapidCurrentId, remaining, timeIsUp,
      tick, restartTimer: () => { if (isHidden()) return; restartTimer(); changed(); },
      addPlayer, removePlayer, renamePlayer, adjustScore,
      openQuestion, showQuestion, enqueue, clearQueue, markCorrect, markWrong, awardClue, nextClue, toggleAnswer, backToBoard,
      openRapid, rapidSay, rapidFail,
      resetGame, endGame, showBoard, setGame, audienceView,
    };
  }

  // ---------- Armar un juego desde el banco ----------
  // Elige una pregunta por nivel de cada categoría, prefiriendo las no usadas.
  function buildGame(bank, catNames, history = [], title = 'Noche de Trivia', rand = Math.random) {
    const pick = (arr) => arr[Math.floor(rand() * arr.length)];
    const categories = catNames.map((name) => {
      const questions = [];
      for (let lv = 1; lv <= 5; lv++) {
        const all = bank.questions.filter((q) => q.category === name && q.level === lv);
        const fresh = all.filter((q) => !history.includes(q.id));
        const q = pick(fresh.length ? fresh : all);
        if (q) questions.push(q);
      }
      const rapids = bank.rapids.filter((r) => r.category === name);
      const freshR = rapids.filter((r) => !history.includes(r.id));
      const rapid = pick(freshR.length ? freshR : rapids) || { prompt: '', answers: [] };
      return { name, questions, rapid };
    });
    return { title, categories };
  }

  const api = { createStore, buildGame, TURN_SECONDS };
  if (typeof module !== 'undefined' && module.exports) module.exports = api;
  else root.TriviaStore = api;
})(typeof window !== 'undefined' ? window : globalThis);
