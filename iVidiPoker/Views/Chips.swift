import SwiftUI

/// Casino chip denominations, largest first.
enum ChipValue: Int, CaseIterable, Identifiable {
    case thousand = 1000, fiveHundred = 500, hundred = 100, twentyFive = 25, five = 5, one = 1
    var id: Int { rawValue }
    private var rgb: (Double, Double, Double) {
        switch self {
        case .thousand: return (0.93, 0.63, 0.05)
        case .fiveHundred: return (0.45, 0.22, 0.62)
        case .hundred: return (0.13, 0.13, 0.15)
        case .twentyFive: return (0.10, 0.52, 0.30)
        case .five: return (0.78, 0.14, 0.14)
        case .one: return (0.88, 0.88, 0.86)
        }
    }
    var color: Color { Color(red: rgb.0, green: rgb.1, blue: rgb.2) }
    /// The same colour, darkened by a fraction (0...1).
    func shade(_ amount: Double) -> Color { Color(red: rgb.0 * (1 - amount), green: rgb.1 * (1 - amount), blue: rgb.2 * (1 - amount)) }
    var ink: Color { self == .one ? Color(red: 0.2, green: 0.2, blue: 0.25) : .white }
    var label: String { rawValue >= 1000 ? "1K" : String(rawValue) }
    /// Splits an amount into chips, largest first.
    static func breakdown(_ amount: Int) -> [(ChipValue, Int)] {
        var rest = max(0, amount)
        return allCases.compactMap { value in
            let count = rest / value.rawValue
            rest -= count * value.rawValue
            return count > 0 ? (value, count) : nil
        }
    }
}

/// A chip seen from above. Drawn at a 60-point reference size and scaled, so text never overflows.
struct ChipView: View {
    let value: ChipValue
    var size: CGFloat = 34
    var body: some View {
        face.frame(width: 60, height: 60).scaleEffect(size / 60).frame(width: size, height: size)
    }
    private var face: some View {
        ZStack {
            Circle().fill(value.color)
            ForEach(0..<6, id: \.self) { index in
                RoundedRectangle(cornerRadius: 2).fill(value == .one ? Color(red: 0.25, green: 0.45, blue: 0.75) : .white)
                    .frame(width: 9, height: 14).offset(y: -23).rotationEffect(.degrees(Double(index) * 60))
            }
            Circle().strokeBorder(value.ink.opacity(0.8), style: StrokeStyle(lineWidth: 1.5, dash: [3, 2.5])).padding(10)
            Circle().fill(value.shade(0.18)).padding(14)
            Text(value.label).font(.system(size: 14, weight: .black, design: .rounded)).foregroundStyle(value.ink)
        }
        .overlay(Circle().strokeBorder(.black.opacity(0.25), lineWidth: 1))
    }
}

/// One chip seen at an angle, for stacks.
private struct ChipSlice: View {
    let value: ChipValue
    let size: CGFloat
    var body: some View {
        ZStack(alignment: .top) {
            Ellipse().fill(value.shade(0.35))
                .overlay(Ellipse().strokeBorder(.white.opacity(value == .one ? 0.2 : 0.55), style: StrokeStyle(lineWidth: size * 0.05, dash: [size * 0.08, size * 0.14])))
                .frame(width: size, height: size * 0.55).offset(y: size * 0.09)
            ChipView(value: value, size: size).scaleEffect(x: 1, y: 0.55).frame(width: size, height: size * 0.55)
        }.frame(width: size, height: size * 0.64, alignment: .top)
    }
}

/// Chips for an amount, in up to three columns of real-looking stacks.
struct ChipStack: View {
    let amount: Int
    var size: CGFloat = 26
    var maxPerColumn = 8
    var body: some View {
        let columns = Array(ChipValue.breakdown(amount).prefix(3))
        HStack(alignment: .bottom, spacing: -size * 0.18) {
            ForEach(columns, id: \.0.id) { value, count in
                VStack(spacing: -size * 0.52) {
                    ForEach(0..<min(count, maxPerColumn), id: \.self) { _ in ChipSlice(value: value, size: size) }
                }
            }
        }
        .shadow(color: .black.opacity(0.35), radius: 2, y: 2)
        .accessibilityHidden(true)
    }
}

/// The back of a card, in the brand's colours.
struct CardBack: View {
    let width: CGFloat
    var body: some View {
        let radius = width * 0.12
        ZStack {
            RoundedRectangle(cornerRadius: radius).fill(LinearGradient(colors: [Color(red: 0.42, green: 0.07, blue: 0.09), Color(red: 0.22, green: 0.03, blue: 0.05)], startPoint: .topLeading, endPoint: .bottomTrailing))
            Diamonds().stroke(Brand.gold.opacity(0.28), lineWidth: max(0.5, width * 0.012)).clipShape(RoundedRectangle(cornerRadius: radius * 0.7)).padding(width * 0.08)
            RoundedRectangle(cornerRadius: radius * 0.7).strokeBorder(Brand.gold.opacity(0.7), lineWidth: max(0.6, width * 0.02)).padding(width * 0.07)
            Image(systemName: "suit.spade.fill").font(.system(size: width * 0.3)).foregroundStyle(Brand.gold.opacity(0.85))
        }
        .frame(width: width, height: width * 1.43)
        .shadow(color: .black.opacity(0.3), radius: 3, y: 2)
        .accessibilityHidden(true)
    }
}

private struct Diamonds: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let step = max(4, rect.width / 6)
        var x = -rect.height
        while x < rect.width + rect.height {
            path.move(to: CGPoint(x: x, y: 0)); path.addLine(to: CGPoint(x: x + rect.height, y: rect.height))
            path.move(to: CGPoint(x: x + rect.height, y: 0)); path.addLine(to: CGPoint(x: x, y: rect.height))
            x += step
        }
        return path
    }
}

/// A card that arrives face down and turns over.
struct FlipCard: View {
    let card: PlayingCard
    let width: CGFloat
    var delay: Double = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var faceUp = false
    var body: some View {
        ZStack {
            CardBack(width: width).rotation3DEffect(.degrees(faceUp ? 180 : 0), axis: (0, 1, 0)).opacity(faceUp ? 0 : 1)
            CardFace(card: card, width: width).rotation3DEffect(.degrees(faceUp ? 0 : -180), axis: (0, 1, 0)).opacity(faceUp ? 1 : 0)
        }
        .onAppear {
            if reduceMotion { faceUp = true } else { withAnimation(.easeInOut(duration: 0.45).delay(delay)) { faceUp = true } }
        }
    }
}
