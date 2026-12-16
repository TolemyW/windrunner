import SwiftUI
import WindRunnerCore

/// A miniature display showing what a command does. Custom layouts are drawn directly on it.
struct DisplayPreview: View {
    let action: WindowAction
    var isEditable = false
    var onChange: (UnitRect) -> Void = { _ in }

    private static let columns = 24, rows = 12

    var body: some View {
        Group {
            switch action {
            case .tile(let unit):
                MiniDisplay { area in
                    if isEditable { grid(in: area) }
                    MiniWindow().modifier(Placed(unit: unit, area: area))
                }
                .overlay { if isEditable { dragArea } }
            case .moveToDisplay(let offset):
                HStack(spacing: 10) {
                    MiniDisplay { area in if offset < 0 { MiniWindow().modifier(Placed(unit: Self.sample, area: area)) } }
                    Image(systemName: offset > 0 ? "arrow.right" : "arrow.left").font(.title2.bold()).foregroundStyle(.tint)
                    MiniDisplay { area in if offset > 0 { MiniWindow().modifier(Placed(unit: Self.sample, area: area)) } }
                }
            case .center:
                MiniDisplay { area in
                    MiniWindow().modifier(Placed(unit: UnitRect(x: 0.25, y: 0.22, width: 0.5, height: 0.56), area: area))
                }
            case .restore:
                MiniDisplay { area in
                    MiniWindow().opacity(0.35).modifier(Placed(unit: .leftHalf, area: area))
                    MiniWindow().modifier(Placed(unit: UnitRect(x: 0.38, y: 0.2, width: 0.45, height: 0.55), area: area))
                }
            }
        }
        .frame(maxWidth: .infinity)
        .animation(.snappy(duration: 0.2), value: action)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Layout preview")
    }

    private static let sample = UnitRect(x: 0.2, y: 0.18, width: 0.6, height: 0.64)

    private func grid(in area: CGSize) -> some View {
        Path { path in
            for column in 1..<Self.columns {
                let x = area.width * Double(column) / Double(Self.columns)
                path.move(to: CGPoint(x: x, y: 0)); path.addLine(to: CGPoint(x: x, y: area.height))
            }
            for row in 1..<Self.rows {
                let y = area.height * Double(row) / Double(Self.rows)
                path.move(to: CGPoint(x: 0, y: y)); path.addLine(to: CGPoint(x: area.width, y: y))
            }
        }
        .stroke(.white.opacity(0.18), lineWidth: 0.5)
    }

    private var dragArea: some View {
        GeometryReader { proxy in
            Color.clear.contentShape(.rect).gesture(DragGesture(minimumDistance: 0).onChanged { drag in
                func cell(_ value: CGFloat, _ length: CGFloat, _ count: Int) -> Int {
                    min(max(Int(value / length * CGFloat(count)), 0), count - 1)
                }
                let x0 = cell(drag.startLocation.x, proxy.size.width, Self.columns)
                let x1 = cell(drag.location.x, proxy.size.width, Self.columns)
                let y0 = cell(drag.startLocation.y, proxy.size.height, Self.rows)
                let y1 = cell(drag.location.y, proxy.size.height, Self.rows)
                onChange(UnitRect(x: Double(min(x0, x1)) / Double(Self.columns), y: Double(min(y0, y1)) / Double(Self.rows),
                                  width: Double(abs(x0 - x1) + 1) / Double(Self.columns),
                                  height: Double(abs(y0 - y1) + 1) / Double(Self.rows)))
            })
        }
    }
}

private struct MiniDisplay<Content: View>: View {
    @ViewBuilder let content: (CGSize) -> Content

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .topLeading) { content(proxy.size) }
                .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
        }
        .background(LinearGradient(colors: [Color(red: 0.20, green: 0.72, blue: 0.72), Color(red: 0.05, green: 0.36, blue: 0.56)],
                                   startPoint: .topTrailing, endPoint: .bottomLeading))
        .clipShape(.rect(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(.primary.opacity(0.25), lineWidth: 1))
        .aspectRatio(16.0 / 10, contentMode: .fit)
    }
}

private struct MiniWindow: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 6)
            .fill(Color(nsColor: .windowBackgroundColor))
            .overlay(alignment: .topLeading) {
                HStack(spacing: 3) {
                    Circle().fill(.red)
                    Circle().fill(.yellow)
                    Circle().fill(.green)
                }
                .frame(width: 22, height: 5).padding(6)
            }
            .clipShape(.rect(cornerRadius: 6))
            .shadow(color: .black.opacity(0.3), radius: 4, y: 2)
    }
}

private struct Placed: ViewModifier {
    let unit: UnitRect
    let area: CGSize

    func body(content: Content) -> some View {
        content.padding(2)
            .frame(width: max(unit.width * area.width, 1), height: max(unit.height * area.height, 1))
            .offset(x: unit.x * area.width, y: unit.y * area.height)
    }
}
