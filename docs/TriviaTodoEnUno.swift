// Trivia: todo el código en un solo archivo, para pegarlo en una app nueva de Swift Playgrounds.
// Pégalo completo en lugar del contenido de MyApp.swift.

import SwiftUI
import UIKit
import Combine

// MARK: - ===== TriviaApp.swift =====

// Punto de entrada. El iPad muestra la vista del presentador (HostRootView).
// Cuando hay una pantalla externa (AirPlay al Apple TV o cable HDMI),
// iPadOS crea una escena aparte y ahí dibujamos la vista del público.

@main
struct TriviaApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @StateObject private var store = GameStore.shared

    var body: some Scene {
        WindowGroup {
            HostRootView()
                .environmentObject(store)
        }
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication,
                     configurationForConnecting connectingSceneSession: UISceneSession,
                     options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        if connectingSceneSession.role == .windowExternalDisplayNonInteractive {
            let config = UISceneConfiguration(name: "Publico", sessionRole: connectingSceneSession.role)
            config.delegateClass = AudienceSceneDelegate.self
            return config
        }
        return UISceneConfiguration(name: nil, sessionRole: connectingSceneSession.role)
    }
}

@MainActor
final class AudienceSceneDelegate: NSObject, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let windowScene = scene as? UIWindowScene else { return }
        let window = UIWindow(windowScene: windowScene)
        let root = AudienceRootView().environmentObject(GameStore.shared)
        window.rootViewController = UIHostingController(rootView: root)
        window.isHidden = false
        self.window = window
        GameStore.shared.externalConnected = true
    }

    func sceneDidDisconnect(_ scene: UIScene) {
        GameStore.shared.externalConnected = false
        window = nil
    }
}

// MARK: - ===== Model.swift =====

// MARK: - Datos

enum QuestionKind {
    case open            // pregunta abierta
    case multipleChoice  // opción múltiple
    case clues           // pregunta especial de pistas
}

struct Question: Identifiable {
    let id = UUID()
    var level: Int                 // 1 a 5, también son los puntos
    var prompt: String
    var kind: QuestionKind = .open
    var options: [String] = []
    var answer: String
    var clues: [String] = []       // solo para .clues, de la más vaga a la más clara
    var hostNotes: String = ""
}

struct RapidRound {
    var prompt: String             // "Menciona 1 ..."
    var answers: [String]          // respuestas válidas
}

struct Category: Identifiable {
    let id = UUID()
    var name: String
    var questions: [Question]
    var rapid: RapidRound
}

struct Player: Identifiable {
    let id = UUID()
    var name: String
    var score: Int = 0
}

struct Elimination: Identifiable {
    let id: UUID      // id del jugador
    let points: Int
}

struct Game {
    var title: String
    var categories: [Category]
}

enum Screen: Equatable {
    case board
    case question(cat: Int, q: Int)
    case rapid(cat: Int)
    case final
}

// MARK: - Estado del juego (compartido por el iPad y la tele)

@MainActor
final class GameStore: ObservableObject {
    static let shared = GameStore()

    let turnSeconds: Double = 30
    let maxQueue = 5
    let maxPlayers = 6

    @Published var game: Game = SampleData.game
    @Published var players: [Player] = (1...3).map { Player(name: "Jugador \($0)") }
    @Published var screen: Screen = .board
    @Published var usedQuestions: Set<UUID> = []
    @Published var usedRapid: Set<Int> = []
    @Published var externalConnected = false

    // Pregunta activa
    @Published var queue: [UUID] = []        // jugadores en el orden en que presionaron
    @Published var turnIndex = 0             // quién tiene el turno dentro de la fila
    @Published var answerShown = false       // la tele muestra la respuesta
    @Published var answeredBy: UUID?         // quién acertó
    @Published var cluesShown = 1            // pistas visibles en la tele

    // Ronda rápida
    @Published var rapidAlive: [UUID] = []
    @Published var rapidTurn = 0
    @Published var rapidSaid: [String] = []
    @Published var rapidEliminated: [Elimination] = []
    @Published var rapidWinner: UUID?
    @Published var rapidPlayerCount = 0

    // Reloj
    @Published var timerStart: Date?
    @Published var pausedRemaining: Double?

    private var ticker: AnyCancellable?

    init() {
        ticker = Timer.publish(every: 0.2, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                Task { @MainActor in self?.tick() }
            }
    }

    // MARK: Ayudantes

    func player(_ id: UUID?) -> Player? {
        guard let id else { return nil }
        return players.first { $0.id == id }
    }

    var currentQuestion: (cat: Category, q: Question)? {
        if case .question(let c, let q) = screen {
            let cat = game.categories[c]
            return (cat, cat.questions[q])
        }
        return nil
    }

    var rapidCategory: Category? {
        if case .rapid(let c) = screen { return game.categories[c] }
        return nil
    }

    /// Jugador con el turno en una pregunta normal.
    var currentPlayerID: UUID? {
        guard answeredBy == nil, turnIndex < queue.count else { return nil }
        return queue[turnIndex]
    }

    /// Jugador con el turno en la ronda rápida.
    var rapidCurrentID: UUID? {
        guard rapidWinner == nil, rapidTurn < rapidAlive.count else { return nil }
        return rapidAlive[rapidTurn]
    }

    private func addPoints(_ id: UUID, _ n: Int) {
        if let i = players.firstIndex(where: { $0.id == id }) { players[i].score += n }
    }

    // MARK: Reloj

    func remaining(at date: Date = .now) -> Double {
        guard let start = timerStart else { return pausedRemaining ?? turnSeconds }
        return max(0, turnSeconds - date.timeIntervalSince(start))
    }

    var timeIsUp: Bool { timerStart == nil && pausedRemaining == 0 }

    func restartTimer() {
        timerStart = .now
        pausedRemaining = nil
    }

    func stopTimer() {
        pausedRemaining = remaining()
        timerStart = nil
    }

    private func tick() {
        guard timerStart != nil, remaining() <= 0 else { return }
        timerStart = nil
        pausedRemaining = 0
        timeUp()
    }

    private func timeUp() {
        switch screen {
        case .question:
            guard let cur = currentQuestion else { return }
            // En pistas: se acabó el tiempo y nadie gana.
            // En normales: quien tenía el turno lo pierde y pasa el siguiente.
            if cur.q.kind != .clues, currentPlayerID != nil { markWrong() }
        case .rapid:
            rapidFail()
        default:
            break
        }
    }

    // MARK: Jugadores

    func addPlayer() {
        guard players.count < maxPlayers else { return }
        players.append(Player(name: "Jugador \(players.count + 1)"))
    }

    func removePlayer(_ id: UUID) {
        guard players.count > 1 else { return }
        players.removeAll { $0.id == id }
    }

    func adjustScore(_ id: UUID, by delta: Int) {
        addPoints(id, delta)
    }

    // MARK: Preguntas del tablero

    func openQuestion(cat: Int, q: Int) {
        queue = []
        turnIndex = 0
        answerShown = false
        answeredBy = nil
        cluesShown = 1
        screen = .question(cat: cat, q: q)
        restartTimer()
    }

    /// El presentador toca a los jugadores en el orden en que presionaron el botón.
    func enqueue(_ id: UUID) {
        guard answeredBy == nil, !queue.contains(id), queue.count < maxQueue else { return }
        queue.append(id)
        if queue.count - 1 == turnIndex { restartTimer() }   // este jugador tiene el turno ahora
    }

    func clearQueue() {
        queue = []
        turnIndex = 0
    }

    func markCorrect() {
        guard let id = currentPlayerID, let cur = currentQuestion else { return }
        addPoints(id, cur.q.level)
        answeredBy = id
        answerShown = true
        stopTimer()
    }

    func markWrong() {
        guard currentPlayerID != nil else { return }
        turnIndex += 1
        if turnIndex < queue.count { restartTimer() } else { stopTimer() }
    }

    /// Pregunta de pistas: cualquiera puede gritar, el presentador marca quién atinó.
    func awardClue(to id: UUID) {
        guard answeredBy == nil, let cur = currentQuestion else { return }
        addPoints(id, cur.q.level)
        answeredBy = id
        answerShown = true
        stopTimer()
    }

    func nextClue() {
        guard let cur = currentQuestion else { return }
        cluesShown = min(cluesShown + 1, cur.q.clues.count)
    }

    func toggleAnswer() { answerShown.toggle() }

    func backToBoard() {
        switch screen {
        case .question:
            if let cur = currentQuestion { usedQuestions.insert(cur.q.id) }
        case .rapid(let c):
            usedRapid.insert(c)
        default:
            break
        }
        timerStart = nil
        pausedRemaining = nil
        screen = .board
    }

    // MARK: Ronda rápida
    // Por turnos, cada quien dice algo de la lista. Repetir, pasar o tardar = eliminado.
    // Puntos: el 1er eliminado 0, el 2do 1, ... y el ganador tantos como jugadores haya.

    func openRapid(cat: Int) {
        guard players.count >= 2 else { return }
        let ids = players.map(\.id)
        let start = cat % ids.count                       // cada ronda empieza alguien distinto
        rapidAlive = Array(ids[start...] + ids[..<start])
        rapidTurn = 0
        rapidSaid = []
        rapidEliminated = []
        rapidWinner = nil
        rapidPlayerCount = ids.count
        screen = .rapid(cat: cat)
        restartTimer()
    }

    func rapidSay(_ answer: String) {
        guard rapidCurrentID != nil, !rapidSaid.contains(answer) else { return }
        rapidSaid.append(answer)
        rapidTurn = (rapidTurn + 1) % rapidAlive.count
        restartTimer()
    }

    func rapidFail() {
        guard let id = rapidCurrentID else { return }
        let points = rapidEliminated.count
        addPoints(id, points)
        rapidEliminated.append(Elimination(id: id, points: points))
        rapidAlive.remove(at: rapidTurn)
        if rapidAlive.count == 1 {
            let winner = rapidAlive[0]
            rapidWinner = winner
            addPoints(winner, rapidPlayerCount)
            stopTimer()
            return
        }
        if rapidTurn >= rapidAlive.count { rapidTurn = 0 }
        restartTimer()
    }

    // MARK: Juego

    func resetGame() {
        for i in players.indices { players[i].score = 0 }
        usedQuestions = []
        usedRapid = []
        timerStart = nil
        pausedRemaining = nil
        screen = .board
    }

    func endGame() {
        timerStart = nil
        screen = .final
    }
}

// MARK: - ===== Theme.swift =====

// Diseño propio: fondo azul noche con morado, acentos ámbar y turquesa.

enum Theme {
    static let background = LinearGradient(
        colors: [Color(red: 0.06, green: 0.07, blue: 0.13), Color(red: 0.14, green: 0.10, blue: 0.24)],
        startPoint: .topLeading, endPoint: .bottomTrailing)
    static let card = Color(red: 0.17, green: 0.16, blue: 0.29)
    static let amber = Color(red: 1.00, green: 0.73, blue: 0.30)
    static let teal = Color(red: 0.32, green: 0.86, blue: 0.78)
    static let coral = Color(red: 0.98, green: 0.43, blue: 0.43)
    static let green = Color(red: 0.36, green: 0.82, blue: 0.47)

    static func font(_ size: CGFloat, _ weight: Font.Weight = .bold) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }
}

/// Celda del tablero, usada en el iPad y en la tele.
struct Tile: View {
    var text: String
    var used: Bool
    var scale: CGFloat
    var color: Color = Theme.amber
    var badge: String? = nil          // ícono solo para el presentador

    var body: some View {
        ZStack(alignment: .topTrailing) {
            RoundedRectangle(cornerRadius: 18 * scale)
                .fill(used ? Color.white.opacity(0.04) : Theme.card)
                .overlay(
                    RoundedRectangle(cornerRadius: 18 * scale)
                        .stroke(color.opacity(used ? 0.08 : 0.45), lineWidth: 2 * scale)
                )
            Text(used ? "" : text)
                .font(Theme.font(60 * scale, .black))
                .foregroundStyle(color)
                .minimumScaleFactor(0.3)
                .lineLimit(1)
                .padding(.horizontal, 8 * scale)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            if let badge, !used {
                Image(systemName: badge)
                    .font(.system(size: 20 * scale, weight: .bold))
                    .foregroundStyle(Theme.teal)
                    .padding(10 * scale)
            }
        }
    }
}

/// Tablero 5x5 más la fila de Ronda rápida.
struct BoardGrid: View {
    @EnvironmentObject var store: GameStore
    var scale: CGFloat
    var interactive: Bool              // true en el iPad

    var body: some View {
        let cats = Array(store.game.categories.enumerated())
        Grid(horizontalSpacing: 14 * scale, verticalSpacing: 14 * scale) {
            GridRow {
                ForEach(cats, id: \.element.id) { _, cat in
                    Text(cat.name.uppercased())
                        .font(Theme.font(30 * scale, .heavy))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        .minimumScaleFactor(0.4)
                        .padding(8 * scale)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(RoundedRectangle(cornerRadius: 18 * scale).fill(Color.white.opacity(0.08)))
                }
            }
            ForEach(1...5, id: \.self) { level in
                GridRow {
                    ForEach(cats, id: \.element.id) { ci, cat in
                        questionCell(ci: ci, cat: cat, level: level)
                    }
                }
            }
            GridRow {
                ForEach(cats, id: \.element.id) { ci, _ in
                    let used = store.usedRapid.contains(ci)
                    Button {
                        store.openRapid(cat: ci)
                    } label: {
                        Tile(text: "RÁPIDA", used: used, scale: scale, color: Theme.teal)
                    }
                    .buttonStyle(.plain)
                    .disabled(!interactive || used || store.players.count < 2)
                }
            }
        }
    }

    @ViewBuilder
    private func questionCell(ci: Int, cat: Category, level: Int) -> some View {
        if let qi = cat.questions.firstIndex(where: { $0.level == level }) {
            let q = cat.questions[qi]
            let used = store.usedQuestions.contains(q.id)
            Button {
                store.openQuestion(cat: ci, q: qi)
            } label: {
                Tile(text: "\(level)", used: used, scale: scale,
                     badge: interactive && q.kind == .clues ? "sparkles" : nil)
            }
            .buttonStyle(.plain)
            .disabled(!interactive || used)
        } else {
            Tile(text: "", used: true, scale: scale)
        }
    }
}

/// Reloj circular de 30 segundos.
struct TimerBadge: View {
    @EnvironmentObject var store: GameStore
    var size: CGFloat

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.1)) { context in
            let remaining = store.remaining(at: context.date)
            let fraction = CGFloat(remaining / store.turnSeconds)
            let color = remaining <= 5 ? Theme.coral : Theme.teal
            ZStack {
                Circle().stroke(Color.white.opacity(0.12), lineWidth: size * 0.1)
                Circle()
                    .trim(from: 0, to: fraction)
                    .stroke(color, style: StrokeStyle(lineWidth: size * 0.1, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Text("\(Int(remaining.rounded(.up)))")
                    .font(Theme.font(size * 0.38, .heavy).monospacedDigit())
                    .foregroundStyle(.white)
            }
            .frame(width: size, height: size)
        }
    }
}

// MARK: - ===== HostViews.swift =====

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

// MARK: - ===== AudienceViews.swift =====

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

// MARK: - ===== SampleData.swift =====
// Juego de ejemplo para probar. Más adelante esto se carga desde el Excel.

enum SampleData {
    static let game = Game(title: "Noche de Trivia", categories: [
        Category(name: "Geografía", questions: [
            Question(level: 1, prompt: "¿Cuál es la capital de México?", answer: "Ciudad de México"),
            Question(level: 2, prompt: "¿Cuál es el río más largo de América del Sur?", kind: .multipleChoice,
                     options: ["Orinoco", "Amazonas", "Paraná", "Magdalena"], answer: "Amazonas"),
            Question(level: 3, prompt: "¿Quién soy?", kind: .clues, answer: "Japón",
                     clues: ["Soy un país de Asia formado por miles de islas",
                             "Tengo más de 100 volcanes activos",
                             "Mi capital es Tokio"]),
            Question(level: 4, prompt: "¿En qué país está el desierto de Atacama?", answer: "Chile"),
            Question(level: 5, prompt: "¿Cuál es el país más pequeño del mundo?", answer: "Ciudad del Vaticano"),
        ], rapid: RapidRound(prompt: "Menciona 1 país de Sudamérica", answers: [
            "Argentina", "Bolivia", "Brasil", "Chile", "Colombia", "Ecuador",
            "Guyana", "Paraguay", "Perú", "Surinam", "Uruguay", "Venezuela"])),

        Category(name: "Videojuegos", questions: [
            Question(level: 1, prompt: "¿Cómo se llama el fontanero más famoso de Nintendo?", answer: "Mario"),
            Question(level: 2, prompt: "¿De qué color es Kirby?", answer: "Rosa"),
            Question(level: 3, prompt: "¿En qué año salió el primer PlayStation en Japón?", kind: .multipleChoice,
                     options: ["1992", "1994", "1996", "1998"], answer: "1994"),
            Question(level: 4, prompt: "¿Quién soy?", kind: .clues, answer: "Link",
                     clues: ["Soy un héroe que casi nunca habla",
                             "Visto de verde y uso espada y escudo",
                             "Siempre ando rescatando a la princesa Zelda"]),
            Question(level: 5, prompt: "¿Quién creó Tetris?", answer: "Alekséi Pázhitnov"),
        ], rapid: RapidRound(prompt: "Menciona 1 habilidad de Kirby", answers: [
            "Espada", "Fuego", "Hielo", "Luchador", "Piedra", "Chispa", "Rayo", "Látigo",
            "Paraguas", "Bomba", "Martillo", "Cortador", "Agua", "Ninja", "Rueda", "Dormir"])),

        Category(name: "Cine", questions: [
            Question(level: 1, prompt: "¿Cómo se llama el vaquero de Toy Story?", answer: "Woody"),
            Question(level: 2, prompt: "¿Quién soy?", kind: .clues, answer: "Titanic",
                     clues: ["Soy una película que ganó 11 premios Óscar",
                             "Me estrené en 1997",
                             "Trato de un barco que choca con un iceberg"]),
            Question(level: 3, prompt: "¿Quién dirigió Jurassic Park?", answer: "Steven Spielberg"),
            Question(level: 4, prompt: "¿Cómo se llama el león protagonista de El Rey León?", kind: .multipleChoice,
                     options: ["Mufasa", "Simba", "Scar", "Nala"], answer: "Simba"),
            Question(level: 5, prompt: "¿Qué director mexicano ganó el Óscar por La forma del agua?", answer: "Guillermo del Toro"),
        ], rapid: RapidRound(prompt: "Menciona 1 película de Pixar", answers: [
            "Toy Story", "Bichos", "Monsters Inc.", "Buscando a Nemo", "Los Increíbles", "Cars",
            "Ratatouille", "WALL-E", "Up", "Valiente", "Intensa-Mente", "Coco", "Soul", "Luca",
            "Red", "Elementos", "Lightyear"])),

        Category(name: "Ciencia", questions: [
            Question(level: 1, prompt: "¿Cuál es el planeta más cercano al Sol?", answer: "Mercurio"),
            Question(level: 2, prompt: "¿Cuál es el símbolo químico del oro?", answer: "Au"),
            Question(level: 3, prompt: "¿Cuántos huesos tiene un adulto?", kind: .multipleChoice,
                     options: ["186", "206", "226", "256"], answer: "206"),
            Question(level: 4, prompt: "¿Qué científica ganó dos premios Nobel en ciencias distintas?", answer: "Marie Curie"),
            Question(level: 5, prompt: "¿Quién soy?", kind: .clues, answer: "Albert Einstein",
                     clues: ["Nací en Alemania en el siglo XIX",
                             "Gané el Nobel de Física en 1921",
                             "Mi ecuación más famosa es E = mc²"]),
        ], rapid: RapidRound(prompt: "Menciona 1 planeta del sistema solar", answers: [
            "Mercurio", "Venus", "Tierra", "Marte", "Júpiter", "Saturno", "Urano", "Neptuno"])),

        Category(name: "Música", questions: [
            Question(level: 1, prompt: "¿Cuántas cuerdas tiene una guitarra común?", answer: "6"),
            Question(level: 2, prompt: "¿De qué país es el grupo ABBA?", kind: .multipleChoice,
                     options: ["Noruega", "Suecia", "Dinamarca", "Finlandia"], answer: "Suecia"),
            Question(level: 3, prompt: "¿Quién canta Despacito junto a Daddy Yankee?", answer: "Luis Fonsi"),
            Question(level: 4, prompt: "¿Quién soy?", kind: .clues, answer: "Juan Gabriel",
                     clues: ["Soy un cantautor mexicano",
                             "Nací en Parácuaro, Michoacán",
                             "Me decían el Divo de Juárez"]),
            Question(level: 5, prompt: "¿Cuántas sinfonías compuso Beethoven?", answer: "9"),
        ], rapid: RapidRound(prompt: "Menciona 1 instrumento de una orquesta sinfónica", answers: [
            "Violín", "Viola", "Violonchelo", "Contrabajo", "Flauta", "Flautín", "Oboe", "Clarinete",
            "Fagot", "Corno", "Trompeta", "Trombón", "Tuba", "Timbales", "Arpa", "Piano", "Platillos"])),
    ])
}
