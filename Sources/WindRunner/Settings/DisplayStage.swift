import SwiftUI
import WindRunnerCore

/// The user's own displays, drawn to scale, with a window showing what the selected command does.
struct DisplayStage: View {
    let action: WindowAction
    let repeats: Bool
    var isEditable = false
    var onChange: (UnitRect) -> Void = { _ in }

    @State private var frames = Displays.fullFrames.sorted { $0.minX < $1.minX }
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let columns = 24, rows = 12

    var body: some View {
        GeometryReader { proxy in
            // While drawing a custom area, one large display is easier to aim at than several small ones.
            let shown = isEditable ? Array(frames.prefix(1)) : frames
            let placed = Self.fit(shown, in: proxy.size, padding: 24)
            ZStack(alignment: .topLeading) {
                ForEach(placed.indices, id: \.self) { index in
                    RoundedRectangle(cornerRadius: 6)
                        .fill(Theme.display)
                        .overlay { if isEditable { grid } }
                        .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Theme.displayEdge.opacity(0.7)))
                        .frame(width: placed[index].width, height: placed[index].height)
                        .offset(x: placed[index].minX, y: placed[index].minY)
                }
                if !placed.isEmpty {
                    let scene = scene(displayCount: placed.count)
                    if let before = scene.other {
                        let rect = Self.rect(for: before.unit, in: placed[before.display])
                        RoundedRectangle(cornerRadius: 4)
                            .strokeBorder(Theme.paper.opacity(0.75), style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                            .frame(width: rect.width, height: rect.height).offset(x: rect.minX, y: rect.minY)
                    }
                    let rect = Self.rect(for: scene.unit, in: placed[scene.display])
                    StageWindow().frame(width: rect.width, height: rect.height).offset(x: rect.minX, y: rect.minY)
                }
                if isEditable, let display = placed.first { drawingArea(over: display) }
            }
            .animation(reduceMotion ? nil : .snappy(duration: 0.28), value: action)
        }
        .background(.primary.opacity(0.05))
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)) { _ in
            frames = Displays.fullFrames.sorted { $0.minX < $1.minX }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Preview on your displays")
    }

    // MARK: What to draw

    private struct Scene {
        var display: Int
        var unit: UnitRect
        /// Dashed: where the window was, or where pressing the shortcut again takes it.
        var other: (display: Int, unit: UnitRect)?
    }

    private static let loose = UnitRect(x: 0.2, y: 0.18, width: 0.6, height: 0.64)

    private func scene(displayCount count: Int) -> Scene {
        let last = count - 1
        switch action {
        case .tile(.leftHalf) where count > 1 && repeats:
            return Scene(display: last, unit: .leftHalf, other: (last - 1, .rightHalf))
        case .tile(.rightHalf) where count > 1 && repeats:
            return Scene(display: 0, unit: .rightHalf, other: (1, .leftHalf))
        case .tile(let unit):
            return Scene(display: 0, unit: unit)
        case .moveToDisplay(let offset):
            guard count > 1 else { return Scene(display: 0, unit: Self.loose) }
            return offset > 0 ? Scene(display: 1, unit: Self.loose, other: (0, Self.loose))
                : Scene(display: 0, unit: Self.loose, other: (1, Self.loose))
        case .center:
            return Scene(display: 0, unit: UnitRect(x: 0.25, y: 0.22, width: 0.5, height: 0.56),
                         other: (0, UnitRect(x: 0.04, y: 0.36, width: 0.5, height: 0.56)))
        case .restore:
            return Scene(display: 0, unit: UnitRect(x: 0.38, y: 0.2, width: 0.45, height: 0.55), other: (0, .leftHalf))
        }
    }

    // MARK: Geometry

    private static func fit(_ frames: [CGRect], in size: CGSize, padding: CGFloat) -> [CGRect] {
        guard let first = frames.first else { return [] }
        let bounds = frames.dropFirst().reduce(first) { $0.union($1) }
        let gap: CGFloat = 6
        let room = CGSize(width: size.width - padding * 2 - gap * CGFloat(frames.count - 1), height: size.height - padding * 2)
        let scale = max(min(room.width / bounds.width, room.height / bounds.height), 0)
        let width = bounds.width * scale + gap * CGFloat(frames.count - 1)
        let origin = CGPoint(x: (size.width - width) / 2, y: (size.height - bounds.height * scale) / 2)
        return frames.enumerated().map { index, frame in
            CGRect(x: origin.x + (frame.minX - bounds.minX) * scale + gap * CGFloat(index),
                   y: origin.y + (frame.minY - bounds.minY) * scale, width: frame.width * scale, height: frame.height * scale)
        }
    }

    private static func rect(for unit: UnitRect, in display: CGRect) -> CGRect {
        CGRect(x: display.minX + unit.x * display.width, y: display.minY + unit.y * display.height,
               width: unit.width * display.width, height: unit.height * display.height).insetBy(dx: 3, dy: 3)
    }

    // MARK: Drawing a custom area

    private var grid: some View {
        Canvas { context, size in
            var path = Path()
            for column in 1..<Self.columns {
                let x = size.width * Double(column) / Double(Self.columns)
                path.move(to: CGPoint(x: x, y: 0)); path.addLine(to: CGPoint(x: x, y: size.height))
            }
            for row in 1..<Self.rows {
                let y = size.height * Double(row) / Double(Self.rows)
                path.move(to: CGPoint(x: 0, y: y)); path.addLine(to: CGPoint(x: size.width, y: y))
            }
            context.stroke(path, with: .color(Theme.displayEdge.opacity(0.35)), lineWidth: 0.5)
        }
    }

    private func drawingArea(over display: CGRect) -> some View {
        Color.clear.contentShape(.rect)
            .gesture(DragGesture(minimumDistance: 0).onChanged { drag in
                func cell(_ value: CGFloat, _ length: CGFloat, _ count: Int) -> Int {
                    min(max(Int(value / length * CGFloat(count)), 0), count - 1)
                }
                let x0 = cell(drag.startLocation.x, display.width, Self.columns), x1 = cell(drag.location.x, display.width, Self.columns)
                let y0 = cell(drag.startLocation.y, display.height, Self.rows), y1 = cell(drag.location.y, display.height, Self.rows)
                onChange(UnitRect(x: Double(min(x0, x1)) / Double(Self.columns), y: Double(min(y0, y1)) / Double(Self.rows),
                                  width: Double(abs(x0 - x1) + 1) / Double(Self.columns),
                                  height: Double(abs(y0 - y1) + 1) / Double(Self.rows)))
            })
            .frame(width: display.width, height: display.height)
            .offset(x: display.minX, y: display.minY)
    }
}

private struct StageWindow: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 4)
            .fill(Theme.paper)
            .overlay(alignment: .topLeading) {
                HStack(spacing: 3) { ForEach(0..<3, id: \.self) { _ in Circle().fill(Theme.display.opacity(0.45)) } }
                    .frame(width: 18, height: 4).padding(6)
            }
            .clipShape(.rect(cornerRadius: 4))
    }
}
