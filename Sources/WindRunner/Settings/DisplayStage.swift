import SwiftUI
import WindRunnerCore

/// Shows what the selected command does, on a picture of the user's own display. Layouts can be changed
/// by dragging; commands that move between displays are shown on the whole arrangement, to scale.
struct DisplayStage: View {
    let action: WindowAction
    let onChange: (UnitRect) -> Void

    @State private var screens = Screen.connected
    @State private var isDragging = false
    @State private var isHovering = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var layout: UnitRect? { if case .tile(let unit) = action { unit } else { nil } }
    private var movesBetweenDisplays: Bool { if case .moveToDisplay = action { true } else { false } }

    var body: some View {
        GeometryReader { proxy in
            let shown = movesBetweenDisplays ? screens.sorted { $0.frame.minX < $1.frame.minX } : Array(screens.prefix(1))
            let placed = Screen.fit(shown, in: proxy.size, padding: 26)
            ZStack(alignment: .topLeading) {
                ForEach(placed.indices, id: \.self) { index in
                    MiniDisplay(screen: placed[index], gridArea: isDragging ? placed[index].usable : nil).place(placed[index].frame)
                }
                if !placed.isEmpty {
                    let scene = scene(displayCount: placed.count)
                    if let before = scene.before {
                        MiniWindow().opacity(0.35).place(Self.rect(for: before.unit, in: placed[before.display].usable))
                    }
                    MiniWindow()
                        .overlay { if layout != nil && (isHovering || isDragging) { ResizeHandles() } }
                        .overlay { if isDragging, let layout { SizeBadge(unit: layout) } }
                        .place(Self.rect(for: scene.unit, in: placed[scene.display].usable))
                }
                if let layout, let display = placed.first {
                    LayoutDragArea(unit: layout, isDragging: $isDragging, isHovering: $isHovering, onChange: onChange)
                        .place(display.usable)
                }
            }
            // While dragging, the window should stay under the pointer instead of catching up with it.
            .animation(reduceMotion || isDragging ? nil : .snappy(duration: 0.28), value: action)
            .animation(.easeOut(duration: 0.15), value: isHovering)
        }
        .background(.primary.opacity(0.04))
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)) { _ in
            screens = Screen.connected
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Preview of the command")
    }

    // MARK: What to draw

    private struct Scene {
        var display: Int
        var unit: UnitRect
        var before: (display: Int, unit: UnitRect)?
    }

    private static let loose = UnitRect(x: 0.18, y: 0.14, width: 0.64, height: 0.7)

    private func scene(displayCount count: Int) -> Scene {
        switch action {
        case .tile(let unit):
            return Scene(display: 0, unit: unit)
        case .moveToDisplay(let offset):
            guard count > 1 else { return Scene(display: 0, unit: Self.loose) }
            return offset > 0 ? Scene(display: 1, unit: Self.loose, before: (0, Self.loose))
                : Scene(display: 0, unit: Self.loose, before: (1, Self.loose))
        case .center:
            return Scene(display: 0, unit: UnitRect(x: 0.25, y: 0.2, width: 0.5, height: 0.6),
                         before: (0, UnitRect(x: 0.04, y: 0.36, width: 0.5, height: 0.6)))
        case .restore:
            return Scene(display: 0, unit: UnitRect(x: 0.38, y: 0.18, width: 0.48, height: 0.6), before: (0, .leftHalf))
        }
    }

    private static func rect(for unit: UnitRect, in area: CGRect) -> CGRect {
        CGRect(x: area.minX + unit.x * area.width, y: area.minY + unit.y * area.height,
               width: unit.width * area.width, height: unit.height * area.height).insetBy(dx: 2, dy: 2)
    }
}

/// A display's frame and the part of it that windows can use, without menu bar and Dock.
private struct Screen {
    var frame: CGRect
    var usable: CGRect

    @MainActor static var connected: [Screen] {
        zip(Displays.fullFrames, Displays.usableAreas).map { Screen(frame: $0, usable: $1) }
    }

    /// Scales the arrangement to fit, with a gap between neighbouring displays for their bezels.
    static func fit(_ screens: [Screen], in size: CGSize, padding: CGFloat) -> [Screen] {
        guard let first = screens.first else { return [] }
        let bounds = screens.dropFirst().reduce(first.frame) { $0.union($1.frame) }
        let gap: CGFloat = 16, gaps = gap * CGFloat(screens.count - 1)
        let scale = max(min((size.width - padding * 2 - gaps) / bounds.width, (size.height - padding * 2) / bounds.height), 0)
        let origin = CGPoint(x: (size.width - bounds.width * scale - gaps) / 2, y: (size.height - bounds.height * scale) / 2)
        return screens.enumerated().map { index, screen in
            func scaled(_ rect: CGRect) -> CGRect {
                CGRect(x: origin.x + (rect.minX - bounds.minX) * scale + gap * CGFloat(index),
                       y: origin.y + (rect.minY - bounds.minY) * scale, width: rect.width * scale, height: rect.height * scale)
            }
            return Screen(frame: scaled(screen.frame), usable: scaled(screen.usable))
        }
    }
}

private extension View {
    func place(_ rect: CGRect) -> some View {
        frame(width: max(rect.width, 1), height: max(rect.height, 1)).offset(x: rect.minX, y: rect.minY)
    }
}

// MARK: - Display

private struct MiniDisplay: View {
    let screen: Screen
    /// Shown while a layout is being dragged.
    let gridArea: CGRect?

    private var menuBar: CGFloat { screen.usable.minY - screen.frame.minY }
    private var dock: CGFloat { screen.frame.maxY - screen.usable.maxY }

    var body: some View {
        ZStack(alignment: .top) {
            Wallpaper()
            if let gridArea {
                LayoutGrid().frame(width: gridArea.width, height: gridArea.height)
                    .offset(x: 0, y: gridArea.minY - screen.frame.minY)
            }
            if menuBar > 3 { MenuBar().frame(height: menuBar) }
            if dock > 8 {
                Dock().frame(height: dock * 0.8).frame(maxHeight: .infinity, alignment: .bottom).padding(.bottom, dock * 0.08)
            }
        }
        .clipShape(.rect(cornerRadius: 7))
        .background {
            RoundedRectangle(cornerRadius: 12).fill(Color(white: 0.07)).padding(-6)
                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.white.opacity(0.16), lineWidth: 1).padding(-6))
                .shadow(color: .black.opacity(0.28), radius: 14, y: 7)
        }
    }
}

/// Layered currents of air, in WindRunner's colors.
private struct Wallpaper: View {
    private static let layers: [(height: Double, swell: Double, phase: Double, top: Color, bottom: Color)] = [
        (0.30, 0.10, 0.2, Color(red: 0.36, green: 0.78, blue: 0.80), Color(red: 0.13, green: 0.52, blue: 0.66)),
        (0.46, 0.12, 1.5, Color(red: 0.20, green: 0.64, blue: 0.74), Color(red: 0.07, green: 0.38, blue: 0.56)),
        (0.62, 0.10, 2.9, Color(red: 0.11, green: 0.47, blue: 0.63), Color(red: 0.04, green: 0.25, blue: 0.43)),
        (0.79, 0.08, 4.3, Color(red: 0.06, green: 0.32, blue: 0.50), Color(red: 0.02, green: 0.14, blue: 0.29)),
    ]

    var body: some View {
        Canvas { context, size in
            let sky = Gradient(colors: [Color(red: 0.98, green: 0.86, blue: 0.72), Color(red: 0.66, green: 0.86, blue: 0.86)])
            context.fill(Path(CGRect(origin: .zero, size: size)),
                         with: .linearGradient(sky, startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height * 0.5)))
            for layer in Self.layers {
                var path = Path()
                path.move(to: CGPoint(x: 0, y: size.height))
                for step in 0...60 {
                    let t = Double(step) / 60
                    let wave = sin(t * .pi * 1.7 + layer.phase) + 0.35 * sin(t * .pi * 3.6 + layer.phase * 1.7)
                    path.addLine(to: CGPoint(x: t * size.width, y: (layer.height + layer.swell * wave) * size.height))
                }
                path.addLine(to: CGPoint(x: size.width, y: size.height))
                path.closeSubpath()
                context.fill(path, with: .linearGradient(
                    Gradient(colors: [layer.top, layer.bottom]),
                    startPoint: CGPoint(x: size.width * 0.3, y: (layer.height - layer.swell) * size.height),
                    endPoint: CGPoint(x: size.width * 0.7, y: size.height)))
            }
        }
    }
}

private struct MenuBar: View {
    var body: some View {
        HStack(spacing: 5) {
            Circle().frame(width: 4, height: 4)
            ForEach([14, 10, 12, 9], id: \.self) { Capsule().frame(width: $0, height: 2.5) }
            Spacer()
            ForEach([4, 5, 16], id: \.self) { Capsule().frame(width: $0, height: 2.5) }
        }
        .foregroundStyle(.white.opacity(0.9))
        .padding(.horizontal, 9)
        .frame(maxHeight: .infinity)
        .background(.black.opacity(0.22))
    }
}

private struct Dock: View {
    private static let icons: [Color] = [.blue, .green, .orange, .pink, .purple, .teal, .yellow]

    var body: some View {
        GeometryReader { proxy in
            let side = proxy.size.height * 0.7
            HStack(spacing: side * 0.25) {
                ForEach(Self.icons, id: \.self) { RoundedRectangle(cornerRadius: side * 0.25).fill($0.gradient).frame(width: side, height: side) }
            }
            .padding(.horizontal, side * 0.3)
            .frame(height: proxy.size.height)
            .background(.white.opacity(0.35), in: .rect(cornerRadius: proxy.size.height * 0.3))
            .frame(maxWidth: .infinity)
        }
    }
}

private struct LayoutGrid: View {
    var body: some View {
        Canvas { context, size in
            var path = Path()
            for column in 1..<LayoutEditor.columns {
                let x = size.width * Double(column) / Double(LayoutEditor.columns)
                path.move(to: CGPoint(x: x, y: 0)); path.addLine(to: CGPoint(x: x, y: size.height))
            }
            for row in 1..<LayoutEditor.rows {
                let y = size.height * Double(row) / Double(LayoutEditor.rows)
                path.move(to: CGPoint(x: 0, y: y)); path.addLine(to: CGPoint(x: size.width, y: y))
            }
            context.stroke(path, with: .color(.white.opacity(0.35)), lineWidth: 0.5)
        }
    }
}

// MARK: - Window

/// An app window with a title bar, a sidebar where there is room, and lines of content.
private struct MiniWindow: View {
    @Environment(\.colorScheme) private var scheme

    private var isDark: Bool { scheme == .dark }
    private var ink: Color { isDark ? .white : .black }

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let hasSidebar = size.width > 150 && size.height > 70
            HStack(spacing: 0) {
                if hasSidebar {
                    VStack(alignment: .leading, spacing: 9) {
                        ForEach([0.72, 0.5, 0.64, 0.42, 0.58], id: \.self) { width in
                            bar(width: width * size.width * 0.2, opacity: width == 0.72 ? 0.3 : 0.14)
                        }
                    }
                    .padding(.top, 28).padding(.leading, 12)
                    .frame(width: size.width * 0.28, height: size.height, alignment: .topLeading)
                    .background(ink.opacity(isDark ? 0.12 : 0.05))
                }
                VStack(alignment: .leading, spacing: 9) {
                    bar(width: size.width * 0.3, height: 7, opacity: 0.32)
                    ForEach([0.92, 0.84, 0.95, 0.6], id: \.self) { width in
                        bar(width: width * size.width * (hasSidebar ? 0.6 : 0.8), opacity: 0.12)
                    }
                    RoundedRectangle(cornerRadius: 5).fill(Theme.displayEdge.opacity(isDark ? 0.35 : 0.22)).padding(.top, 4)
                }
                .padding(.top, 28).padding([.horizontal, .bottom], 14)
                .frame(width: size.width * (hasSidebar ? 0.72 : 1), height: size.height, alignment: .topLeading)
            }
            .overlay(alignment: .topLeading) {
                HStack(spacing: 4) {
                    Circle().fill(Color(red: 1.0, green: 0.37, blue: 0.34))
                    Circle().fill(Color(red: 1.0, green: 0.74, blue: 0.18))
                    Circle().fill(Color(red: 0.16, green: 0.79, blue: 0.25))
                }
                .frame(width: 26, height: 6).padding(10)
            }
        }
        .background(isDark ? Color(white: 0.15) : .white)
        .clipShape(.rect(cornerRadius: 7))
        .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(ink.opacity(isDark ? 0.25 : 0.12), lineWidth: 0.5))
        .shadow(color: .black.opacity(0.35), radius: 9, y: 4)
    }

    private func bar(width: CGFloat, height: CGFloat = 5, opacity: Double) -> some View {
        Capsule().fill(ink.opacity(opacity)).frame(width: max(width, 1), height: height)
    }
}

/// Round handles on the corners and edges, as in Apple's own layout tools.
private struct ResizeHandles: View {
    private static let positions: [UnitPoint] = [.topLeading, .top, .topTrailing, .leading, .trailing, .bottomLeading, .bottom, .bottomTrailing]

    var body: some View {
        GeometryReader { proxy in
            RoundedRectangle(cornerRadius: 7).strokeBorder(Color.accentColor, lineWidth: 1.5)
            ForEach(Self.positions, id: \.self) { position in
                Circle().fill(.white).overlay(Circle().strokeBorder(Color.accentColor, lineWidth: 1.5))
                    .shadow(color: .black.opacity(0.25), radius: 1.5, y: 0.5)
                    .frame(width: 9, height: 9)
                    .position(x: position.x * proxy.size.width, y: position.y * proxy.size.height)
            }
        }
        .allowsHitTesting(false)
        .transition(.opacity)
    }
}

private struct SizeBadge: View {
    let unit: UnitRect

    var body: some View {
        Text("\(Int((unit.width * 100).rounded()))% × \(Int((unit.height * 100).rounded()))%")
            .font(.system(size: 12, weight: .semibold)).monospacedDigit().foregroundStyle(.white)
            .padding(.horizontal, 10).padding(.vertical, 5)
            .background(.black.opacity(0.72), in: .capsule)
            .fixedSize()
    }
}
