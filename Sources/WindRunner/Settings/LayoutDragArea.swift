import SwiftUI
import WindRunnerCore

/// Covers the pictured display and lets the user resize, move or draw the layout with the mouse.
///
/// Uses AppKit for its cursor handling, and so that dragging works on the first click into the window.
struct LayoutDragArea: NSViewRepresentable {
    let unit: UnitRect
    @Binding var isDragging: Bool
    @Binding var isHovering: Bool
    let onChange: (UnitRect) -> Void

    func makeNSView(context: Context) -> DragView { DragView() }

    func updateNSView(_ view: DragView, context: Context) {
        view.unit = unit
        view.onChange = onChange
        view.onDragging = { isDragging = $0 }
        view.onHovering = { isHovering = $0 }
    }

    final class DragView: NSView {
        var unit = UnitRect.full
        var onChange: (UnitRect) -> Void = { _ in }
        var onDragging: (Bool) -> Void = { _ in }
        var onHovering: (Bool) -> Void = { _ in }
        private var editor: LayoutEditor?

        override var isFlipped: Bool { true }
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
        override var mouseDownCanMoveWindow: Bool { false }

        override func updateTrackingAreas() {
            super.updateTrackingAreas()
            trackingAreas.forEach(removeTrackingArea)
            addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .mouseMoved, .cursorUpdate, .activeInKeyWindow, .inVisibleRect], owner: self))
        }

        override func mouseEntered(with event: NSEvent) { onHovering(true) }
        override func mouseExited(with event: NSEvent) { onHovering(false) }
        override func cursorUpdate(with event: NSEvent) { updateCursor(event) }
        override func mouseMoved(with event: NSEvent) { updateCursor(event) }

        override func mouseDown(with event: NSEvent) {
            let point = point(of: event)
            editor = LayoutEditor(unit: unit, start: point, in: bounds.size)
            if LayoutEditor.part(at: point, of: unit, in: bounds.size) == .inside { NSCursor.closedHand.set() }
            onDragging(true)
        }

        override func mouseDragged(with event: NSEvent) {
            guard let changed = editor?.unit(draggedTo: point(of: event)), changed != unit else { return }
            unit = changed
            onChange(changed)
        }

        override func mouseUp(with event: NSEvent) {
            editor = nil
            onDragging(false)
            updateCursor(event)
        }

        private func point(of event: NSEvent) -> CGPoint { convert(event.locationInWindow, from: nil) }

        private func updateCursor(_ event: NSEvent) {
            Self.cursor(for: LayoutEditor.part(at: point(of: event), of: unit, in: bounds.size)).set()
        }

        private static func cursor(for part: LayoutEditor.Part) -> NSCursor {
            switch part {
            case .edges(_, vertical: 0): return .resizeLeftRight
            case .edges(horizontal: 0, _): return .resizeUpDown
            case .edges(let horizontal, let vertical):
                guard #available(macOS 15, *) else { return .crosshair }
                let position: NSCursor.FrameResizePosition = switch (horizontal < 0, vertical < 0) {
                case (true, true): .topLeft
                case (false, true): .topRight
                case (true, false): .bottomLeft
                case (false, false): .bottomRight
                }
                return .frameResize(position: position, directions: .all)
            case .inside: return .openHand
            case .outside: return .crosshair
            }
        }
    }
}
