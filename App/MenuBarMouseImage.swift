import AppKit

/// A vector-backed template; AppKit supplies the menu bar's current tint and scale.
func makeMenuBarMouseImage() -> NSImage {
    let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
        NSColor.black.setStroke()
        let shell = NSBezierPath(roundedRect: NSRect(x: 3.5, y: 1.2, width: 11, height: 15.6),
                                 xRadius: 5.5, yRadius: 5.5)
        shell.lineWidth = 1.4
        shell.stroke()

        let buttons = NSBezierPath()
        buttons.lineWidth = 1.4
        buttons.lineCapStyle = .round
        buttons.move(to: NSPoint(x: 3.7, y: 11))
        buttons.line(to: NSPoint(x: 14.3, y: 11))
        buttons.move(to: NSPoint(x: 9, y: 16.5))
        buttons.line(to: NSPoint(x: 9, y: 15.2))
        buttons.move(to: NSPoint(x: 9, y: 12.2))
        buttons.line(to: NSPoint(x: 9, y: 11))
        buttons.stroke()

        let wheel = NSBezierPath()
        wheel.lineWidth = 2
        wheel.lineCapStyle = .round
        wheel.move(to: NSPoint(x: 9, y: 13.1))
        wheel.line(to: NSPoint(x: 9, y: 14.3))
        wheel.stroke()
        return true
    }
    image.isTemplate = true
    image.accessibilityDescription = "Right Click More"
    return image
}
