// Dibuja la vista del público a partir de store.audienceView(). La usan la tele y la miniatura del iPad.
(function () {
  'use strict';
  const esc = (t) => String(t == null ? '' : t).replace(/[&<>"]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));

  // Reloj circular (SVG). data-deadline lo actualiza tickTimers().
  function timerSvg(cls) {
    return `<svg class="timer ${cls || ''}" viewBox="0 0 100 100">
      <circle cx="50" cy="50" r="42" fill="none" stroke="rgba(255,255,255,.12)" stroke-width="10"/>
      <circle class="arc" cx="50" cy="50" r="42" fill="none" stroke="#52dbc7" stroke-width="10" stroke-linecap="round"
        transform="rotate(-90 50 50)" stroke-dasharray="263.9" stroke-dashoffset="0"/>
      <text class="num" x="50" y="50" text-anchor="middle" dominant-baseline="central" fill="#fff" font-size="34" font-weight="900">30</text>
    </svg>`;
  }

  function render(el, v) {
    if (!v) { el.innerHTML = '<div class="aud"><div class="pad"><div class="waiting">Esperando al presentador…</div></div></div>'; return; }
    let body = '';
    if (v.screen === 'board') {
      const n = v.board.cats.length;
      body = `<div class="title">${esc(v.title)}</div>
        <div class="board" style="grid-template-columns: repeat(${n}, 1fr)">
          ${v.board.cats.map((c) => `<div class="cat">${esc(c.name)}</div>`).join('')}
          ${[0, 1, 2, 3, 4].map((i) => v.board.cats.map((c) => {
            const l = c.levels[i];
            return `<div class="tile ${l.used ? 'used' : ''}">${l.used ? '' : l.level}</div>`;
          }).join('')).join('')}
          ${v.board.cats.map((c) => `<div class="tile rapid ${c.rapidUsed ? 'used' : ''}">RÁPIDA</div>`).join('')}
        </div>`;
    } else if (v.screen === 'question') {
      const q = v.question;
      let status = '';
      if (q.turn) status = `<div class="turn">Turno de ${esc(q.turn)}</div>`;
      else if (v.timer.up && !q.answeredBy) status = `<div class="turn bad">¡Se acabó el tiempo!</div>`;
      const main = q.kind === 'clues'
        ? `<div class="clues">${q.clues.map((c) => `<div>“${esc(c)}…”</div>`).join('')}</div>`
        : `<div class="big">${esc(q.prompt)}</div>`;
      const opts = q.options.length
        ? `<div class="opts">${q.options.map((o, i) => `<div class="${q.answer != null && o === q.answer ? 'right' : ''}">${'ABCDEF'[i]}&nbsp; ${esc(o)}</div>`).join('')}</div>` : '';
      const reveal = q.answer != null
        ? `<div class="reveal">${q.answeredBy ? `<div class="who">¡${esc(q.answeredBy)} acertó! +${q.level}</div>` : ''}<div class="ans">${esc(q.answer)}</div></div>` : '';
      body = `<div class="head"><span>${esc(q.cat.toUpperCase())} · ${q.level} PTS</span>${timerSvg()}</div>${status}${main}${opts}${reveal}`;
    } else if (v.screen === 'rapid') {
      const r = v.rapid;
      const status = r.winner
        ? `<div class="turn" style="color:var(--amber)">¡${esc(r.winner)} gana la ronda! +${r.winnerPoints}</div>`
        : (r.turn ? `<div class="turn" style="color:var(--amber)">Turno de ${esc(r.turn)}</div>` : '');
      body = `<div class="head teal"><span>RONDA RÁPIDA · ${esc(r.cat.toUpperCase())}</span>${timerSvg()}</div>
        <div class="big" style="margin:0">${esc(r.prompt)}</div>${status}
        <div class="said">${r.said.map((x) => `<span>${esc(x)}</span>`).join('')}</div>
        <div class="players">${r.players.map((p) => `<div class="${p.out ? 'out' : ''} ${p.current ? 'cur' : ''}">${esc(p.name)}${p.out ? ` +${p.points}` : ''}</div>`).join('')}</div>`;
    } else if (v.screen === 'final') {
      body = `<div class="title" style="font-size:8cqh">Resultados</div>
        <div class="final">${v.final.map((p, i) => `<div><span>${i + 1}. ${esc(p.name)}</span><span>${p.score}</span></div>`).join('')}</div>`;
    }
    el.innerHTML = `<div class="aud"><div class="pad">${body}</div></div>`;
    // Guarda el momento en que el reloj llega a cero, según el reloj de este aparato
    const deadline = v.timer.running ? Date.now() + v.timer.remaining * 1000 : null;
    el.querySelectorAll('svg.timer').forEach((s) => {
      s.dataset.deadline = deadline == null ? '' : deadline;
      s.dataset.fixed = v.timer.remaining;
      s.dataset.total = v.timer.total;
    });
    tickTimers(el);
  }

  // Actualiza los relojes (llamar cada ~100 ms).
  function tickTimers(root) {
    (root || document).querySelectorAll('svg.timer').forEach((s) => {
      const total = Number(s.dataset.total || 30);
      const rem = s.dataset.deadline ? Math.max(0, (Number(s.dataset.deadline) - Date.now()) / 1000) : Number(s.dataset.fixed || total);
      const arc = s.querySelector('.arc');
      arc.setAttribute('stroke-dashoffset', String(263.9 * (1 - rem / total)));
      arc.setAttribute('stroke', rem <= 5 ? '#fa6e6e' : '#52dbc7');
      s.querySelector('.num').textContent = String(Math.ceil(rem));
    });
  }

  window.TriviaAudience = { render, tickTimers, timerSvg, esc };
})();
