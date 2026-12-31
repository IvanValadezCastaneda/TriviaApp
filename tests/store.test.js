// Pruebas de las reglas: node tests/store.test.js
const assert = require('assert');
const fs = require('fs');
const path = require('path');
const { createStore, buildGame } = require('../web/store.js');
const window = {}; eval(fs.readFileSync(path.join(__dirname, '../web/sample.js'), 'utf8'));
const game = window.TRIVIA_SAMPLE;

let t = 0; const now = () => t;
const st = createStore({ game, now });
const [a, b, c] = st.state.players.map((p) => p.id);

// Pregunta normal: fila, incorrecto, tiempo agotado, correcto
st.openQuestion(0, 3); // nivel 4

// Se abre oculta: la tele no recibe la pregunta, el reloj no corre y nadie puede contestar
const hiddenView = JSON.stringify(st.audienceView());
assert.ok(!hiddenView.includes(game.categories[0].questions[3].prompt));
st.enqueue(a); st.toggleAnswer(); st.restartTimer();
t += 60000; st.tick();
assert.strictEqual(st.currentPlayerId(), null);
assert.strictEqual(st.audienceView().question.answer, null);
assert.strictEqual(st.remaining(), 30);
st.showQuestion();
assert.strictEqual(st.audienceView().question.prompt, game.categories[0].questions[3].prompt);
assert.ok(st.audienceView().timer.running);
t += 5000; st.showQuestion();              // tocar otra vez no reinicia el reloj
assert.strictEqual(st.remaining(), 25);

st.enqueue(a); st.enqueue(b); st.enqueue(c);
assert.strictEqual(st.currentPlayerId(), a);
st.markWrong();
assert.strictEqual(st.currentPlayerId(), b);
t += 31000; st.tick();                     // b se queda sin tiempo
assert.strictEqual(st.currentPlayerId(), c);
assert.ok(st.remaining() > 29);
st.markCorrect();
assert.strictEqual(st.player(c).score, 4);
assert.strictEqual(st.player(a).score, 0);   // fallar no resta
assert.strictEqual(st.audienceView().question.answer, game.categories[0].questions[3].answer);
st.backToBoard();
assert.ok(st.audienceView().board.cats[0].levels[3].used);

// La tele no ve la respuesta antes de revelarla
const mc = game.categories.flatMap((c, ci) => c.questions.map((q, qi) => ({ q, ci, qi }))).find((x) => x.q.kind === 'mc');
st.openQuestion(mc.ci, mc.qi);
assert.deepStrictEqual(st.audienceView().question.options, []);   // las opciones tampoco se adelantan
st.showQuestion();
assert.deepStrictEqual(st.audienceView().question.options, mc.q.options);
assert.strictEqual(st.audienceView().question.answer, null);
st.backToBoard();

// Pistas: 30 s totales, nadie gana si se acaba
const clueIdx = game.categories[0].questions.findIndex((q) => q.kind === 'clues');
st.openQuestion(0, clueIdx);
st.nextClue(); st.awardClue(a);            // oculta: ni pistas ni puntos
assert.strictEqual(st.audienceView().question.clues.length, 0);
assert.strictEqual(st.player(a).score, 0);
st.showQuestion();
assert.strictEqual(st.audienceView().question.clues.length, 1);
st.nextClue();
assert.strictEqual(st.audienceView().question.clues.length, 2);
t += 31000; st.tick();
assert.ok(st.timeIsUp());
st.backToBoard();

// Ronda rápida con 3 jugadores: 0, 1 y el ganador 3
const before = st.state.players.map((p) => p.score);
st.openRapid(1); // empieza el jugador 1 % 3 = b
assert.strictEqual(st.rapidCurrentId(), b);
assert.strictEqual(st.audienceView().rapid.prompt, '');
st.rapidSay('Espada'); st.rapidFail(); t += 60000; st.tick();
assert.strictEqual(st.rapidCurrentId(), b);   // oculta: nadie juega ni pierde
assert.deepStrictEqual(st.audienceView().rapid.said, []);
st.showQuestion();
st.rapidSay('Espada');                     // b dice algo, turno de c
assert.strictEqual(st.rapidCurrentId(), c);
st.rapidFail();                            // c eliminado: 0 pts
assert.strictEqual(st.rapidCurrentId(), a);
t += 31000; st.tick();                     // a sin tiempo: 1 pt, gana b con 3
assert.strictEqual(st.player(c).score - before[2], 0);
assert.strictEqual(st.player(a).score - before[0], 1);
assert.strictEqual(st.player(b).score - before[1], 3);
assert.strictEqual(st.audienceView().rapid.winner, st.player(b).name);

// Armar juego desde un banco
const bank = { questions: game.categories.flatMap((c) => c.questions), rapids: game.categories.map((c) => c.rapid) };
const g = buildGame(bank, ['Cine', 'Música'], []);
assert.strictEqual(g.categories.length, 2);
assert.strictEqual(g.categories[0].questions.length, 5);
console.log('Todas las pruebas pasaron');
