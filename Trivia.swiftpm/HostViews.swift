import SwiftUI

// Lo que ve el presentador en el iPad: todo, incluidas las respuestas.

struct HostRootView: View {
    @EnvironmentObject var store: GameStore

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            HStack(spacing: 0) {
                Group {
                    switch store.screen {
                    case .board, .final: HostBoard()
                    case .question: HostQuestion()
                    case .rapid: HostRapid()
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(20)

                HostSidebar()
                    .frame(width: 320)
                    .background(Color.black.opacity(0.25))
            }
        }
        .preferredColorScheme(.dark)
    }
}

// MARK: - Barra lateral: tele, jugadores, puntajes

struct HostSidebar: View {
    @EnvironmentObject var store: GameStore
    @State private var confirmReset = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Image(systemName: store.externalConnected ? "tv.fill" : "tv.slash")
                Text(store.externalConnected ? "Tele conectada" : "Sin tele (haz AirPlay)")
            }
            .font(Theme.font(15, .semibold))
            .foregroundStyle(store.externalConnected ? Theme.green : Color.white.opacity(0.6))

            // Vista previa de lo que ve el público
            AudienceRootView()
                .aspectRatio(16 / 9, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(.white.opacity(0.2)))
                .allowsHitTesting(false)

            Text("Jugadores").font(Theme.font(20, .heavy)).foregroundStyle(Theme.amber)

            ScrollView {
                VStack(spacing: 8) {
                    ForEach($store.players) { $p in
                        HStack(spacing: 6) {
                            TextField("Nombre", text: $p.name)
                                .font(Theme.font(17, .semibold))
                                .disabled(store.screen != .board)
                            Text("\(p.score)")
                                .font(Theme.font(22, .heavy).monospacedDigit())
                                .foregroundStyle(Theme.amber)
                                .frame(minWidth: 36)
                            Button { store.adjustScore(p.id, by: -1) } label: { Image(systemName: "minus.circle") }
                            Button { store.adjustScore(p.id, by: 1) } label: { Image(systemName: "plus.circle") }
                            if store.screen == .board {
                                Button { store.removePlayer(p.id) } label: { Image(systemName: "xmark.circle") }
                                    .tint(Theme.coral)
                            }
                        }
                        .padding(10)
                        .background(RoundedRectangle(cornerRadius: 10).fill(Theme.card))
                    }
                }
            }

            if store.screen == .board {
                Button { store.addPlayer() } label: {
                    Label("Agregar jugador", systemImage: "person.badge.plus").frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .disabled(store.players.count >= store.maxPlayers)

                HStack {
                    Button("Reiniciar") { confirmReset = true }
                        .buttonStyle(.bordered).tint(Theme.coral)
                    Button("Terminar juego") { store.endGame() }
                        .buttonStyle(.borderedProminent).tint(Theme.amber)
                }
                .frame(maxWidth: .infinity)
            } else if store.screen == .final {
                Button("Volver a tabla") { store.screen = .board }
                    .buttonStyle(.borderedProminent).tint(Theme.amber)
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(16)
        .confirmationDialog("¿Reiniciar el juego? Se borran los puntajes.", isPresented: $confirmReset, titleVisibility: .visible) {
            Button("Reiniciar", role: .destructive) { store.resetGame() }
        }
    }
}

// MARK: - Tablero

struct HostBoard: View {
    @EnvironmentObject var store: GameStore

    var body: some View {
        GeometryReader { geo in
            VStack(alignment: .leading, spacing: 10) {
                Text(store.screen == .final ? "Mostrando resultados en la tele" : "Toca una celda para abrirla")
                    .font(Theme.font(16, .semibold))
                    .foregroundStyle(.white.opacity(0.6))
                BoardGrid(scale: max(0.45, min(geo.size.height / 1000, 0.8)), interactive: store.screen == .board)
            }
        }
    }
}

// MARK: - Pregunta

struct HostQuestion: View {
    @EnvironmentObject var store: GameStore

    var body: some View {
        if let cur = store.currentQuestion {
            let q = cur.q
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack {
                        VStack(alignment: .leading) {
                            Text("\(cur.cat.name) · nivel \(q.level) · \(q.level) pts")
                                .font(Theme.font(18, .heavy)).foregroundStyle(Theme.amber)
                            Text(kindName(q.kind)).font(Theme.font(14)).foregroundStyle(.white.opacity(0.6))
                        }
                        Spacer()
                        TimerBadge(size: 70)
                        Button("Reiniciar tiempo") { store.restartTimer() }.buttonStyle(.bordered)
                    }

                    if q.kind == .clues {
                        cluesSection(q)
                    } else {
                        Text(q.prompt).font(Theme.font(28, .bold)).foregroundStyle(.white)
                        if q.kind == .multipleChoice {
                            ForEach(q.options, id: \.self) { option in
                                Text(option)
                                    .font(Theme.font(20, option == q.answer ? .heavy : .regular))
                                    .foregroundStyle(option == q.answer ? Theme.green : .white)
                            }
                        }
                    }

                    // Respuesta: solo la ve el presentador
                    VStack(alignment: .leading, spacing: 4) {
                        Text("RESPUESTA (solo tú)").font(Theme.font(12, .heavy)).foregroundStyle(.white.opacity(0.5))
                        Text(q.answer).font(Theme.font(26, .heavy)).foregroundStyle(Theme.green)
                        if !q.hostNotes.isEmpty {
                            Text(q.hostNotes).font(Theme.font(15)).foregroundStyle(.white.opacity(0.7))
                        }
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 12).fill(Theme.card))

                    if q.kind == .clues {
                        whoGuessed(q)
                    } else {
                        queueSection()
                    }

                    HStack {
                        Button(store.answerShown ? "Ocultar respuesta" : "Mostrar respuesta") { store.toggleAnswer() }
                            .buttonStyle(.bordered)
                        Spacer()
                        Button("Volver a tabla") { store.backToBoard() }
                            .buttonStyle(.borderedProminent).tint(Theme.amber)
                    }
                }
            }
        }
    }

    private func kindName(_ k: QuestionKind) -> String {
        switch k {
        case .open: return "Pregunta abierta"
        case .multipleChoice: return "Opción múltiple"
        case .clues: return "Especial: pistas"
        }
    }

    // Fila de turnos: el presentador toca a los jugadores en el orden en que presionaron.
    @ViewBuilder
    private func queueSection() -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("¿Quién presionó? (tócalos en orden, máx. \(store.maxQueue))")
                .font(Theme.font(15, .semibold)).foregroundStyle(.white.opacity(0.7))
            HStack {
                ForEach(store.players) { p in
                    let pos = store.queue.firstIndex(of: p.id)
                    Button {
                        store.enqueue(p.id)
                    } label: {
                        Text(pos.map { "\($0 + 1). \(p.name)" } ?? p.name)
                            .font(Theme.font(16, .bold))
                            .padding(.horizontal, 12).padding(.vertical, 10)
                            .background(Capsule().fill(p.id == store.currentPlayerID ? Theme.amber
                                                       : (pos != nil ? Theme.card : Color.white.opacity(0.1))))
                            .foregroundStyle(p.id == store.currentPlayerID ? Color.black : .white)
                    }
                    .buttonStyle(.plain)
                    .disabled(store.answeredBy != nil)
                }
            }
            HStack {
                if let p = store.player(store.currentPlayerID) {
                    Text("Turno: \(p.name)").font(Theme.font(20, .heavy))
                    Button { store.markCorrect() } label: { Label("Correcto", systemImage: "checkmark") }
                        .buttonStyle(.borderedProminent).tint(Theme.green)
                    Button { store.markWrong() } label: { Label("Incorrecto", systemImage: "xmark") }
                        .buttonStyle(.borderedProminent).tint(Theme.coral)
                } else if let p = store.player(store.answeredBy) {
                    Text("\(p.name) acertó (+\(store.currentQuestion?.q.level ?? 0))")
                        .font(Theme.font(20, .heavy)).foregroundStyle(Theme.green)
                } else if !store.queue.isEmpty {
                    Text("Nadie más en la fila. Puedes mostrar la respuesta.")
                        .font(Theme.font(16)).foregroundStyle(.white.opacity(0.7))
                }
                Spacer()
                if !store.queue.isEmpty && store.answeredBy == nil {
                    Button("Limpiar fila") { store.clearQueue() }.buttonStyle(.bordered)
                }
            }
        }
    }

    @ViewBuilder
    private func cluesSection(_ q: Question) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(q.clues.enumerated()), id: \.offset) { i, clue in
                Text("\(i + 1). \(clue)")
                    .font(Theme.font(22, i < store.cluesShown ? .bold : .regular))
                    .foregroundStyle(i < store.cluesShown ? Color.white : Color.white.opacity(0.35))
            }
            Button {
                store.nextClue()
            } label: {
                Label("Siguiente pista", systemImage: "text.append")
            }
            .buttonStyle(.borderedProminent).tint(Theme.teal)
            .disabled(store.cluesShown >= q.clues.count)
        }
    }

    @ViewBuilder
    private func whoGuessed(_ q: Question) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            if let p = store.player(store.answeredBy) {
                Text("\(p.name) atinó (+\(q.level))").font(Theme.font(20, .heavy)).foregroundStyle(Theme.green)
            } else {
                Text("¿Quién atinó?").font(Theme.font(15, .semibold)).foregroundStyle(.white.opacity(0.7))
                HStack {
                    ForEach(store.players) { p in
                        Button(p.name) { store.awardClue(to: p.id) }
                            .buttonStyle(.bordered).tint(Theme.green)
                    }
                }
            }
        }
    }
}

// MARK: - Ronda rápida

struct HostRapid: View {
    @EnvironmentObject var store: GameStore

    var body: some View {
        if let cat = store.rapidCategory {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    VStack(alignment: .leading) {
                        Text("Ronda rápida · \(cat.name)").font(Theme.font(18, .heavy)).foregroundStyle(Theme.teal)
                        Text(cat.rapid.prompt).font(Theme.font(26, .bold))
                    }
                    Spacer()
                    TimerBadge(size: 70)
                    Button("Reiniciar tiempo") { store.restartTimer() }.buttonStyle(.bordered)
                }

                HStack {
                    if let p = store.player(store.rapidWinner) {
                        Text("Ganó \(p.name) (+\(store.rapidPlayerCount))")
                            .font(Theme.font(22, .heavy)).foregroundStyle(Theme.amber)
                    } else if let p = store.player(store.rapidCurrentID) {
                        Text("Turno: \(p.name)").font(Theme.font(22, .heavy)).foregroundStyle(Theme.amber)
                        Button { store.rapidFail() } label: {
                            Label("Falló / pasó / repitió", systemImage: "xmark")
                        }
                        .buttonStyle(.borderedProminent).tint(Theme.coral)
                    }
                    Spacer()
                    Text("Eliminados: " + store.rapidEliminated.compactMap { e in
                        store.player(e.id).map { "\($0.name) +\(e.points)" }
                    }.joined(separator: ", "))
                    .font(Theme.font(14)).foregroundStyle(.white.opacity(0.7))
                }

                Text("Toca la respuesta que dijo (solo tú ves la lista completa)")
                    .font(Theme.font(14, .semibold)).foregroundStyle(.white.opacity(0.6))
                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 10)], spacing: 10) {
                        ForEach(cat.rapid.answers, id: \.self) { answer in
                            let said = store.rapidSaid.contains(answer)
                            Button {
                                store.rapidSay(answer)
                            } label: {
                                Text(answer)
                                    .font(Theme.font(16, .semibold))
                                    .strikethrough(said)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                                    .background(RoundedRectangle(cornerRadius: 10)
                                        .fill(said ? Color.white.opacity(0.05) : Theme.card))
                                    .foregroundStyle(said ? Color.white.opacity(0.35) : Color.white)
                            }
                            .buttonStyle(.plain)
                            .disabled(said || store.rapidWinner != nil)
                        }
                    }
                }

                HStack {
                    Spacer()
                    Button("Volver a tabla") { store.backToBoard() }
                        .buttonStyle(.borderedProminent).tint(Theme.amber)
                }
            }
        }
    }
}
