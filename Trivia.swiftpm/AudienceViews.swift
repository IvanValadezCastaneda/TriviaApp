import SwiftUI

// Lo que ve el público en la tele. Nunca muestra respuestas que no se han revelado.

struct AudienceRootView: View {
    @EnvironmentObject var store: GameStore

    var body: some View {
        GeometryReader { geo in
            let s = min(geo.size.height / 1080, geo.size.width / 1920)
            ZStack {
                Theme.background
                switch store.screen {
                case .board: AudienceBoard(s: s)
                case .question: AudienceQuestion(s: s)
                case .rapid: AudienceRapid(s: s)
                case .final: AudienceFinal(s: s)
                }
            }
            .animation(.easeInOut(duration: 0.35), value: store.screen)
        }
        .ignoresSafeArea()
        .preferredColorScheme(.dark)
    }
}

struct AudienceBoard: View {
    @EnvironmentObject var store: GameStore
    var s: CGFloat

    var body: some View {
        VStack(spacing: 24 * s) {
            Text(store.game.title)
                .font(Theme.font(58 * s, .heavy))
                .foregroundStyle(Theme.amber)
            BoardGrid(scale: s, interactive: false)
        }
        .padding(50 * s)
    }
}

struct AudienceQuestion: View {
    @EnvironmentObject var store: GameStore
    var s: CGFloat

    var body: some View {
        if let cur = store.currentQuestion {
            let q = cur.q
            VStack(spacing: 36 * s) {
                HStack {
                    Text("\(cur.cat.name.uppercased())  ·  \(q.level) PTS")
                        .font(Theme.font(40 * s, .heavy))
                        .foregroundStyle(Theme.amber)
                    Spacer()
                    TimerBadge(size: 130 * s)
                }

                if let id = store.currentPlayerID, let p = store.player(id) {
                    Text("Turno de \(p.name)")
                        .font(Theme.font(44 * s, .bold))
                        .foregroundStyle(Theme.teal)
                } else if store.timeIsUp && store.answeredBy == nil {
                    Text("¡Se acabó el tiempo!")
                        .font(Theme.font(44 * s, .bold))
                        .foregroundStyle(Theme.coral)
                }

                Spacer(minLength: 0)

                if q.kind == .clues {
                    VStack(alignment: .leading, spacing: 26 * s) {
                        ForEach(Array(q.clues.prefix(store.cluesShown).enumerated()), id: \.offset) { _, clue in
                            Text("“\(clue)…”")
                                .font(Theme.font(64 * s, .semibold))
                                .foregroundStyle(.white)
                                .transition(.move(edge: .bottom).combined(with: .opacity))
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .animation(.easeOut(duration: 0.4), value: store.cluesShown)
                } else {
                    Text(q.prompt)
                        .font(Theme.font(80 * s, .bold))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        .minimumScaleFactor(0.4)
                }

                if q.kind == .multipleChoice {
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 24 * s) {
                        ForEach(Array(q.options.enumerated()), id: \.offset) { i, option in
                            let isAnswer = store.answerShown && option == q.answer
                            Text("\(["A", "B", "C", "D", "E", "F"][min(i, 5)])  \(option)")
                                .font(Theme.font(48 * s, .bold))
                                .foregroundStyle(isAnswer ? Color.black : .white)
                                .frame(maxWidth: .infinity)
                                .padding(26 * s)
                                .background(RoundedRectangle(cornerRadius: 20 * s)
                                    .fill(isAnswer ? Theme.green : Theme.card))
                        }
                    }
                }

                Spacer(minLength: 0)

                if store.answerShown {
                    VStack(spacing: 12 * s) {
                        if let p = store.player(store.answeredBy) {
                            Text("¡\(p.name) acertó! +\(q.level)")
                                .font(Theme.font(44 * s, .bold))
                                .foregroundStyle(Theme.green)
                        }
                        Text(q.answer)
                            .font(Theme.font(76 * s, .black))
                            .foregroundStyle(Theme.amber)
                    }
                    .transition(.scale.combined(with: .opacity))
                }
            }
            .padding(60 * s)
            .animation(.spring(response: 0.4, dampingFraction: 0.8), value: store.answerShown)
        }
    }
}

struct AudienceRapid: View {
    @EnvironmentObject var store: GameStore
    var s: CGFloat

    var body: some View {
        if let cat = store.rapidCategory {
            VStack(spacing: 30 * s) {
                HStack {
                    Text("RONDA RÁPIDA  ·  \(cat.name.uppercased())")
                        .font(Theme.font(40 * s, .heavy))
                        .foregroundStyle(Theme.teal)
                    Spacer()
                    TimerBadge(size: 130 * s)
                }
                Text(cat.rapid.prompt)
                    .font(Theme.font(76 * s, .bold))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)

                if let p = store.player(store.rapidWinner) {
                    Text("¡\(p.name) gana la ronda! +\(store.rapidPlayerCount)")
                        .font(Theme.font(56 * s, .heavy))
                        .foregroundStyle(Theme.amber)
                } else if let p = store.player(store.rapidCurrentID) {
                    Text("Turno de \(p.name)")
                        .font(Theme.font(52 * s, .bold))
                        .foregroundStyle(Theme.amber)
                }

                // Respuestas que ya se dijeron (las que faltan nunca se muestran)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 300 * s), spacing: 16 * s)], spacing: 16 * s) {
                    ForEach(store.rapidSaid, id: \.self) { said in
                        Text(said)
                            .font(Theme.font(36 * s, .semibold))
                            .foregroundStyle(.white)
                            .padding(.vertical, 14 * s)
                            .frame(maxWidth: .infinity)
                            .background(Capsule().fill(Theme.card))
                    }
                }
                Spacer(minLength: 0)

                HStack(spacing: 20 * s) {
                    ForEach(store.players) { p in
                        let out = store.rapidEliminated.first { $0.id == p.id }
                        VStack(spacing: 6 * s) {
                            Text(p.name)
                                .font(Theme.font(34 * s, .bold))
                                .strikethrough(out != nil)
                            if let out { Text("+\(out.points)").font(Theme.font(28 * s)) }
                        }
                        .foregroundStyle(out == nil ? Color.white : Color.white.opacity(0.35))
                        .padding(18 * s)
                        .frame(maxWidth: .infinity)
                        .background(RoundedRectangle(cornerRadius: 18 * s)
                            .stroke(p.id == store.rapidCurrentID ? Theme.amber : Color.clear, lineWidth: 4 * s))
                    }
                }
            }
            .padding(60 * s)
        }
    }
}

struct AudienceFinal: View {
    @EnvironmentObject var store: GameStore
    var s: CGFloat

    var body: some View {
        let ranked = store.players.sorted { $0.score > $1.score }
        VStack(spacing: 30 * s) {
            Text("Resultados")
                .font(Theme.font(80 * s, .heavy))
                .foregroundStyle(Theme.amber)
            ForEach(Array(ranked.enumerated()), id: \.element.id) { i, p in
                HStack {
                    Text("\(i + 1).  \(p.name)")
                    Spacer()
                    Text("\(p.score)").monospacedDigit()
                }
                .font(Theme.font(i == 0 ? 64 * s : 48 * s, .bold))
                .foregroundStyle(i == 0 ? Theme.amber : .white)
                .padding(.horizontal, 40 * s)
                .padding(.vertical, 18 * s)
                .background(RoundedRectangle(cornerRadius: 20 * s).fill(Theme.card))
            }
        }
        .padding(.horizontal, 300 * s)
        .padding(.vertical, 60 * s)
    }
}
