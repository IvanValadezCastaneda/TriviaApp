// Pantalla del presentador (iPad). Lo ve todo, incluidas las respuestas.
(function () {
  'use strict';
  const { createStore, buildGame } = window.TriviaStore;
  const A = window.TriviaAudience;
  const F = window.TriviaFonts;
  const esc = A.esc;
  const $ = (sel) => document.querySelector(sel);
  const LS_STATE = 'trivia.state.v1', LS_BANK = 'trivia.bank.v1', LS_CODE = 'trivia.code.v1', LS_THEME = 'trivia.theme.v1';

  // ---------- Estado (se guarda en el iPad para no perder el juego) ----------
  let saved = null;
  try { saved = JSON.parse(localStorage.getItem(LS_STATE) || 'null'); } catch (_) {}
  let bank = null;
  try { bank = JSON.parse(localStorage.getItem(LS_BANK) || 'null'); } catch (_) {}
  let code = localStorage.getItem(LS_CODE);
  if (!code) { code = window.TriviaSync.randomCode(); localStorage.setItem(LS_CODE, code); }

  // Paleta escogida: la usa el iPad y viaja a la tele con la vista del público.
  let theme = A.themeId(localStorage.getItem(LS_THEME));
  document.documentElement.dataset.theme = theme;
  function useTheme(id) {
    theme = A.themeId(id);
    localStorage.setItem(LS_THEME, theme);
    document.documentElement.dataset.theme = theme;
  }
  // Cada juego nuevo usa la siguiente paleta. Se llama antes de cambiar el juego para que la tele reciba todo junto.
  function nextTheme() {
    const i = A.THEMES.findIndex((t) => t.id === theme);
    useTheme(A.THEMES[(i + 1) % A.THEMES.length].id);
  }
  const view = () => ({ ...store.audienceView(), theme });

  let saveTimer = null;
  const store = createStore({
    game: window.TRIVIA_SAMPLE,
    saved,
    onChange: () => {
      render();
      sync.send(view());
      clearTimeout(saveTimer);
      saveTimer = setTimeout(() => localStorage.setItem(LS_STATE, JSON.stringify(store.state)), 300);
    },
  });

  // ---------- Conexión con la tele ----------
  let connText = 'Conectando…', connOk = false;
  const sync = window.TriviaSync.host({
    code,
    getView: () => view(),
    getFonts: () => F.message(),
    onStatus: (msg, ok) => { connText = msg; connOk = ok; renderConn(); },
  });
  setInterval(() => sync.send(view()), 3000);   // mantiene el reloj sincronizado
  setInterval(() => { store.tick(); A.tickTimers(); }, 100);

  function teleUrl() { return location.href.replace(/[^/]*([?#].*)?$/, '') + 'tele.html?c=' + code; }

  // ---------- Dibujo ----------
  let panel = null; // 'bank', 'fonts' o 'themes' cuando está abierto un panel

  function render() {
    renderMain();
    renderSide();
    A.render($('#preview'), view());
    setHostTimers();
    renderPanel();
  }

  function setHostTimers() {
    const deadline = store.state.timer.start != null ? Date.now() + store.remaining() * 1000 : '';
    document.querySelectorAll('#main svg.timer').forEach((s) => {
      s.dataset.deadline = deadline; s.dataset.fixed = store.remaining(); s.dataset.total = store.TURN_SECONDS;
    });
    A.tickTimers($('#main'));
  }

  function renderConn() {
    $('#conn').innerHTML = `<span class="dot ${connOk ? 'on' : ''}"></span>${esc(connText)}<br>
      Código de la tele: <b>${code}</b><br>
      <span class="small muted">En el iPhone abre: ${esc(teleUrl())}</span>`;
  }

  function renderSide() {
    const s = store.state;
    const onBoard = s.screen.type === 'board';
    const focused = document.activeElement && document.activeElement.closest && document.activeElement.closest('#players');
    if (!focused) {
      $('#players').innerHTML = s.players.map((p) => `
        <div class="player">
          <input type="text" value="${esc(p.name)}" data-rename="${p.id}" ${onBoard ? '' : 'disabled'}>
          <span class="score">${p.score}</span>
          <button data-act="adjustScore" data-id="${p.id}" data-n="-1">−</button>
          <button data-act="adjustScore" data-id="${p.id}" data-n="1">+</button>
          ${onBoard ? `<button data-act="removePlayer" data-id="${p.id}" aria-label="Quitar jugador">×</button>` : ''}
        </div>`).join('');
    }
    $('#sidebtns').innerHTML = onBoard ? `
        <button data-act="addPlayer" ${s.players.length >= store.MAX_PLAYERS ? 'disabled' : ''}>Agregar jugador</button>
        <div class="row"><button data-act="confirmReset" class="grow">Reiniciar</button><button data-act="endGame" class="primary grow">Terminar juego</button></div>
        <button data-act="openBank">Banco de preguntas / armar juego</button>
        <div class="row"><button data-act="openThemes" class="grow">Colores</button><button data-act="openFonts" class="grow">Fuentes</button></div>`
      : s.screen.type === 'final' ? `<button data-act="showBoard" class="primary">Volver a tabla</button>` : '';
  }

  // Botón para mostrar en la tele la pregunta que el presentador está leyendo.
  const showBtn = (label) => `<button class="primary show" data-act="showQuestion">${label}</button>`;
  const restartBtn = (hidden) => `<button data-act="restartTimer" ${hidden ? 'disabled' : ''}>Reiniciar tiempo</button>`;

  function renderMain() {
    const s = store.state;
    const t = s.screen.type;
    const m = $('#main');
    if (t === 'board' || t === 'final') {
      const cats = s.game.categories;
      m.innerHTML = `<div class="muted small" style="margin-bottom:8px">${t === 'final' ? 'Mostrando resultados en la tele' : 'Toca una celda para abrirla. La etiqueta "Especial" solo se ve aquí, no en la tele.'}</div>
        <div class="hboard" style="grid-template-columns: repeat(${cats.length}, 1fr)">
          ${cats.map((c) => `<div class="cat">${esc(c.name)}</div>`).join('')}
          ${[1, 2, 3, 4, 5].map((lv) => cats.map((c, ci) => {
            const qi = c.questions.findIndex((q) => q.level === lv);
            const q = c.questions[qi];
            const used = !q || s.usedQ.includes(q.id);
            return `<button class="${used ? 'used' : 't' + (ci % 3 + 1)}" ${used || t === 'final' ? 'disabled' : ''} data-act="openQuestion" data-cat="${ci}" data-q="${qi}">${lv}${q && q.kind === 'clues' && !used ? '<span class="badge">Especial</span>' : ''}</button>`;
          }).join('')).join('')}
          ${cats.map((c, ci) => {
            const used = s.usedRapid.includes(ci) || !c.rapid || !c.rapid.answers.length;
            return `<button class="rapid ${used ? 'used' : ''}" ${used || t === 'final' || s.players.length < 2 ? 'disabled' : ''} data-act="openRapid" data-cat="${ci}">RÁPIDA</button>`;
          }).join('')}
        </div>`;
    } else if (t === 'question') {
      const { cat, q } = store.currentQuestion();
      const st = s.q;
      const kindName = { open: 'Pregunta abierta', mc: 'Opción múltiple', clues: 'Especial: pistas' }[q.kind];
      let body = '';
      if (q.kind === 'clues') {
        body = `${q.clues.map((c, i) => `<div class="clue ${!st.hidden && i < st.cluesShown ? 'on' : ''}">${i + 1}. ${esc(c)}</div>`).join('')}
          ${st.hidden ? showBtn('Mostrar la primera pista en la tele')
            : `<button class="teal" data-act="nextClue" ${st.cluesShown >= q.clues.length ? 'disabled' : ''}>Siguiente pista</button>`}`;
      } else {
        body = `<div class="prompt">${esc(q.prompt)}</div>` + (q.kind === 'mc'
          ? q.options.map((o, i) => `<div class="opt ${o === q.answer ? 'right' : ''}">${'ABCD'[i]}) ${esc(o)}</div>`).join('') : '') + (st.hidden ? showBtn('Mostrar la pregunta en la tele') : '');
      }
      const answerBox = `<div class="answerbox"><div class="small muted">RESPUESTA (solo tú)</div><div class="a">${esc(q.answer)}</div>
        ${q.notes ? `<div class="muted">${esc(q.notes)}</div>` : ''}</div>`;
      let turns = '';
      if (st.hidden) {
        turns = '<div class="muted">La tele todavía no muestra la pregunta. El reloj arranca y se puede contestar cuando la muestres.</div>';
      } else if (q.kind === 'clues') {
        turns = st.answeredBy
          ? `<h3 style="color:var(--green)">${esc(store.player(st.answeredBy).name)} atinó (+${q.level})</h3>`
          : `<div class="muted">¿Quién atinó?</div><div class="row">${s.players.map((p) => `<button class="ok" data-act="awardClue" data-id="${p.id}">${esc(p.name)}</button>`).join('')}</div>`;
      } else {
        const cur = store.currentPlayerId();
        turns = `<div class="muted">¿Quién presionó? Tócalos en orden (máx. ${store.MAX_QUEUE})</div>
          <div class="row">${s.players.map((p) => {
            const pos = st.queue.indexOf(p.id);
            return `<button class="chip ${p.id === cur ? 'turn' : pos >= 0 ? 'inq' : ''}" data-act="enqueue" data-id="${p.id}" ${st.answeredBy ? 'disabled' : ''}>${pos >= 0 ? pos + 1 + '. ' : ''}${esc(p.name)}</button>`;
          }).join('')}</div>
          <div class="row" style="margin-top:10px">
            ${cur ? `<b style="font-size:20px">Turno: ${esc(store.player(cur).name)}</b>
              <button class="ok" data-act="markCorrect">Correcto</button><button class="bad" data-act="markWrong">Incorrecto</button>`
              : st.answeredBy ? `<b style="color:var(--green);font-size:20px">${esc(store.player(st.answeredBy).name)} acertó (+${q.level})</b>`
              : st.queue.length ? '<span class="muted">Nadie más en la fila. Puedes mostrar la respuesta.</span>' : ''}
            <span class="grow"></span>
            ${st.queue.length && !st.answeredBy ? '<button data-act="clearQueue">Limpiar fila</button>' : ''}
          </div>`;
      }
      m.innerHTML = `<div class="qhead"><div class="grow"><b>${esc(cat.name)} · nivel ${q.level} · ${q.level} pts</b><div class="muted small">${kindName}</div></div>
          ${A.timerSvg()}${restartBtn(st.hidden)}</div>
        ${body}${answerBox}${turns}
        <div class="row" style="margin-top:18px"><button data-act="toggleAnswer" ${st.hidden ? 'disabled' : ''}>${st.answerShown ? 'Ocultar respuesta' : 'Mostrar respuesta'}</button>
          <span class="grow"></span><button class="primary" data-act="backToBoard">Volver a tabla</button></div>`;
    } else if (t === 'rapid') {
      const cat = s.game.categories[s.screen.cat];
      const r = s.rapid;
      const cur = store.rapidCurrentId();
      m.innerHTML = `<div class="qhead"><div class="grow"><b style="color:var(--teal)">Ronda rápida · ${esc(cat.name)}</b><div class="prompt" style="margin:4px 0">${esc(cat.rapid.prompt)}</div></div>
          ${A.timerSvg()}${restartBtn(r.hidden)}</div>
        ${r.hidden ? showBtn('Mostrar la pregunta en la tele') : ''}
        <div class="row">
          ${r.winner ? `<b style="color:var(--amber);font-size:22px">Ganó ${esc(store.player(r.winner).name)} (+${r.count})</b>`
            : cur ? `<b style="color:var(--amber);font-size:22px">Turno: ${esc(store.player(cur).name)}</b><button class="bad" data-act="rapidFail" ${r.hidden ? 'disabled' : ''}>Falló / pasó / repitió</button>` : ''}
          <span class="grow"></span>
          <span class="muted small">Eliminados: ${r.elim.map((e) => esc((store.player(e.id) || {}).name) + ' +' + e.points).join(', ') || '—'}</span>
        </div>
        <div class="muted small" style="margin-top:12px">Toca la respuesta que dijo (solo tú ves la lista completa)</div>
        <div class="answers">${cat.rapid.answers.map((a) => {
          const said = r.said.includes(a);
          return `<button class="${said ? 'said' : ''}" data-act="rapidSay" data-a="${esc(a)}" ${said || r.winner || r.hidden ? 'disabled' : ''}>${esc(a)}</button>`;
        }).join('')}</div>
        <div class="row" style="margin-top:18px"><span class="grow"></span><button class="primary" data-act="backToBoard">Volver a tabla</button></div>`;
    }
  }

  // ---------- Panel del banco de preguntas ----------
  let picked = new Set();
  let bankMsg = '';
  function renderPanel() {
    const el = $('#panel');
    if (panel === 'fonts') { renderFonts(el); return; }
    if (panel === 'themes') { renderThemes(el); return; }
    if (panel !== 'bank') { el.innerHTML = ''; return; }
    const cats = bank ? window.TriviaBank.summary(bank) : [];
    el.innerHTML = `<div class="panel"><div>
      <h2 style="margin-top:0">Banco de preguntas</h2>
      <p class="muted">Carga tu Excel (plantilla Banco_de_preguntas.xlsx). Se guarda en este iPad.</p>
      <div class="row"><label class="primary" style="background:var(--amber);color:#1a1300;padding:10px 14px;border-radius:12px;font-weight:700">
        Cargar Excel <input id="xlsx" type="file" accept=".xlsx,.xls,.csv" style="display:none"></label>
        <button data-act="useSample">Usar juego de ejemplo</button></div>
      ${bankMsg ? `<p>${bankMsg}</p>` : ''}
      ${bank ? `<h3>Escoge 5 categorías</h3>
        <div class="catpick">${cats.map((c) => `<label><input type="checkbox" data-pick="${esc(c.name)}" ${picked.has(c.name) ? 'checked' : ''}>
          <span><b>${esc(c.name)}</b><br><span class="small muted">${c.count} preguntas · ${c.levels}/5 niveles · ${c.rapids ? 'con' : 'sin'} ronda rápida</span></span></label>`).join('')}</div>
        <div class="row"><input type="text" id="gtitle" placeholder="Nombre del juego" value="Noche de Trivia" style="max-width:260px">
          <span class="grow"></span><button class="primary" data-act="buildGame" ${picked.size < 1 || picked.size > 6 ? 'disabled' : ''}>Armar juego (${picked.size})</button></div>
        <p class="small muted">La app toma una pregunta por nivel de cada categoría, prefiriendo las que no has usado. Armar un juego nuevo reinicia el tablero (los puntajes se quedan).</p>` : ''}
      <div class="row"><span class="grow"></span><button data-act="closePanel">Cerrar</button></div>
    </div></div>`;
    const input = $('#xlsx');
    if (input) input.onchange = async () => {
      const f = input.files[0]; if (!f) return;
      try {
        const wb = XLSX.read(await f.arrayBuffer(), { type: 'array' });
        bank = window.TriviaBank.fromWorkbook(wb, XLSX);
        localStorage.setItem(LS_BANK, JSON.stringify(bank));
        picked = new Set();
        bankMsg = `${bank.questions.length} preguntas y ${bank.rapids.length} rondas rápidas cargadas.` +
          (bank.skipped.length ? ` <span class="muted">Se omitieron ${bank.skipped.length}: ${esc(bank.skipped.join(', '))}</span>` : '');
      } catch (e) { bankMsg = 'No pude leer el archivo: ' + esc(e.message); }
      renderPanel();
    };
  }

  // ---------- Panel de fuentes ----------
  let fontMsg = '';
  function renderFonts(el) {
    const row = (slot) => {
      const f = F.loaded[slot];
      const lacks = f ? [...f.missing, ...f.skip] : [];
      return `<h3>${F.SLOTS[slot].label}</h3>
        <div class="sample ${slot}">Noche de Trivia ¿Qué país? ¡Sí! 1234567890</div>
        <p class="small muted">${f ? `Fuente: ${esc(f.name)}.` : 'Usa la fuente del sistema.'}
          ${lacks.length ? `No trae: ${esc(lacks.join(' '))}. Eso se dibuja con otra fuente.` : ''}</p>
        <div class="row"><label class="filebtn">Escoger archivo <input type="file" data-font="${slot}"></label>
          ${f ? `<button data-act="removeFont" data-slot="${slot}">Quitar</button>` : ''}</div>`;
    };
    el.innerHTML = `<div class="panel"><div>
      <h2 style="margin-top:0">Fuentes de la tele</h2>
      <p class="muted">Escoge archivos .otf o .ttf. Se guardan en este iPad y llegan solas a la tele cuando se conecta.</p>
      ${fontMsg ? `<p style="color:var(--coral)">${esc(fontMsg)}</p>` : ''}
      ${Object.keys(F.SLOTS).map(row).join('')}
      <div class="row"><span class="grow"></span><button class="primary" data-act="closePanel">Listo</button></div>
    </div></div>`;
  }
  async function changeFont(work) {
    fontMsg = '';
    try { await work(); } catch (e) { fontMsg = 'No pude usar el archivo: ' + e.message; }
    sync.send(F.message());
    renderPanel();
  }

  // ---------- Panel de colores ----------
  function renderThemes(el) {
    el.innerHTML = `<div class="panel"><div>
      <h2 style="margin-top:0">Colores</h2>
      <p class="muted">Cada juego nuevo pasa a la siguiente paleta. Si escoges otra aquí, cambia al momento en el iPad y en la tele.</p>
      <div class="themes">${A.THEMES.map((t) => `<button data-act="setTheme" data-theme-id="${t.id}" class="${t.id === theme ? 'on' : ''}">
        <span data-theme="${t.id}"><i></i><i></i><i></i><i></i><i></i></span>${esc(t.name)}</button>`).join('')}</div>
      <div class="row"><span class="grow"></span><button class="primary" data-act="closePanel">Listo</button></div>
    </div></div>`;
  }

  // ---------- Acciones ----------
  document.addEventListener('click', (e) => {
    const b = e.target.closest('[data-act]');
    if (!b || b.disabled) return;
    const d = b.dataset;
    switch (d.act) {
      case 'openQuestion': store.openQuestion(+d.cat, +d.q); break;
      case 'openRapid': store.openRapid(+d.cat); break;
      case 'adjustScore': store.adjustScore(d.id, +d.n); break;
      case 'removePlayer': if (confirm('¿Quitar a este jugador?')) store.removePlayer(d.id); break;
      case 'confirmReset': if (confirm('¿Reiniciar el juego? Se borran los puntajes y el tablero.')) { nextTheme(); store.resetGame(); } break;
      case 'enqueue': case 'awardClue': store[d.act](d.id); break;
      case 'rapidSay': store.rapidSay(d.a); break;
      case 'openBank': panel = 'bank'; renderPanel(); break;
      case 'openThemes': panel = 'themes'; renderPanel(); break;
      case 'setTheme':
        useTheme(d.themeId);
        sync.send(view()); render(); break;
      case 'openFonts': panel = 'fonts'; fontMsg = ''; renderPanel(); break;
      case 'removeFont': changeFont(() => F.remove(d.slot)); break;
      case 'closePanel': panel = null; renderPanel(); break;
      case 'useSample': nextTheme(); store.setGame(window.TRIVIA_SAMPLE); panel = null; renderPanel(); break;
      case 'buildGame': {
        const title = ($('#gtitle').value || 'Noche de Trivia').trim();
        nextTheme();
        store.setGame(buildGame(bank, [...picked], store.state.history, title));
        panel = null; renderPanel(); break;
      }
      default: if (typeof store[d.act] === 'function') store[d.act]();
    }
  });
  document.addEventListener('change', (e) => {
    const t = e.target;
    if (t.dataset.rename) store.renamePlayer(t.dataset.rename, t.value.trim() || 'Jugador');
    if (t.dataset.font && t.files[0]) changeFont(() => F.setFile(t.dataset.font, t.files[0]));
    if (t.dataset.pick) { t.checked ? picked.add(t.dataset.pick) : picked.delete(t.dataset.pick); renderPanel(); }
  });

  renderConn();
  render();
  F.restore().then(() => sync.send(F.message()));
})();
