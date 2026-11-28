import SwiftUI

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
