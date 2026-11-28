import SwiftUI
import Combine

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
                MainActor.assumeIsolated { self?.tick() }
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
