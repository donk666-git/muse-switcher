import Cocoa

private let tints: [NSColor] = [
    NSColor(srgbRed: 0.39, green: 0.68, blue: 1.00, alpha: 1),
    NSColor(srgbRed: 0.14, green: 0.78, blue: 0.71, alpha: 1),
    NSColor(srgbRed: 0.64, green: 0.55, blue: 0.98, alpha: 1),
    NSColor(srgbRed: 1.00, green: 0.56, blue: 0.34, alpha: 1)
]

private func capsule(_ rect: NSRect) -> NSBezierPath {
    NSBezierPath(roundedRect: rect, xRadius: rect.height/2, yRadius: rect.height/2)
}

private class HoverButton: NSButton {
    var hovered = false { didSet { needsDisplay = true } }
    private var tracking: NSTrackingArea?

    override init(frame: NSRect) {
        super.init(frame: frame)
        isBordered = false
        title = ""
        focusRingType = .none
        setButtonType(.momentaryChange)
    }
    required init?(coder: NSCoder) { fatalError() }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: .zero, options: [.activeAlways, .mouseEnteredAndExited, .inVisibleRect],
                                  owner: self, userInfo: nil)
        addTrackingArea(area)
        tracking = area
    }
    override func mouseEntered(with event: NSEvent) { hovered = true }
    override func mouseExited(with event: NSEvent) { hovered = false }
    override func resetCursorRects() { addCursorRect(bounds, cursor: .pointingHand) }
}

private final class AccountButton: HoverButton {
    let account: Account
    let portrait: NSImage?
    let tint: NSColor
    let named: Bool
    var selected = false {
        didSet {
            setAccessibilityValue(selected ? "当前账号" : nil)
            needsDisplay = true
        }
    }
    private static let font = NSFont.systemFont(ofSize: 12, weight: .medium)

    init(account: Account, named: Bool, portrait: NSImage?) {
        self.account = account
        self.named = named
        self.portrait = portrait
        tint = tints[(account.id - 1) % tints.count]
        let width = (account.name as NSString).size(withAttributes: [.font: Self.font]).width
        super.init(frame: NSRect(x: 0, y: 2, width: named ? 44 + min(92, ceil(width)) : 34, height: 34))
        let description = "\(account.name) · " + (account.isNative ? "主账号" : "账号 \(account.id)")
        let label = account.name == "主账号" || account.name == "账号 \(account.id)" ? account.name : description
        toolTip = label
        setAccessibilityLabel(label)
    }
    required init?(coder: NSCoder) { fatalError() }

    override func draw(_ dirtyRect: NSRect) {
        let dark = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        let accent = dark ? tint : (tint.blended(withFraction: 0.25, of: .black) ?? tint)
        let pressed = isHighlighted
        let shape = capsule(bounds.insetBy(dx: 2, dy: 2))
        if hovered || pressed || (selected && named) {
            accent.withAlphaComponent(pressed ? 0.32 : (hovered ? 0.21 : 0.12)).setFill()
            shape.fill()
        }
        if selected {
            accent.setStroke()
            shape.lineWidth = NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast ? 2.5 : 1.75
            shape.stroke()
        }
        let diameter: CGFloat = pressed ? 23 : (hovered && !selected ? 28 : 25)
        let rect = NSRect(x: 17 - diameter/2, y: 17 - diameter/2, width: diameter, height: diameter)
        let clip = NSBezierPath(ovalIn: rect)
        NSGraphicsContext.saveGraphicsState()
        clip.addClip()
        if let portrait, portrait.size.width > 0, portrait.size.height > 0 {
            let size = portrait.size
            let side = min(size.width, size.height)
            let source = NSRect(x: (size.width - side)/2, y: (size.height - side)/2, width: side, height: side)
            portrait.draw(in: rect, from: source, operation: .sourceOver, fraction: 1, respectFlipped: true,
                          hints: [.interpolation: NSImageInterpolation.high.rawValue])
        } else {
            let top = tint.blended(withFraction: 0.31, of: .white) ?? tint
            NSGradient(starting: top, ending: tint)?.draw(in: rect, angle: 70)
            let text = NSAttributedString(string: account.badge, attributes: [
                .font: NSFont.systemFont(ofSize: account.isNative ? 12 : 13, weight: .semibold),
                .foregroundColor: tint.blended(withFraction: 0.73, of: .black) ?? .black
            ])
            text.draw(at: NSPoint(x: (34 - text.size().width)/2, y: (34 - text.size().height)/2))
        }
        NSGraphicsContext.restoreGraphicsState()
        NSColor.labelColor.withAlphaComponent(0.13).setStroke()
        clip.lineWidth = 0.5
        clip.stroke()
        if named {
            let style = NSMutableParagraphStyle()
            style.lineBreakMode = .byTruncatingTail
            let text = NSAttributedString(string: account.name, attributes: [
                .font: Self.font, .foregroundColor: NSColor.labelColor, .paragraphStyle: style
            ])
            text.draw(in: NSRect(x: 34, y: (34 - text.size().height)/2, width: bounds.width - 44,
                                 height: ceil(text.size().height)))
        }
    }
}

private final class Grip: HoverButton {
    var onMove: ((NSRect, NSPoint, Bool) -> Void)?
    private var offset: NSPoint?
    private var dragging = false
    override func resetCursorRects() { addCursorRect(bounds, cursor: .openHand) }
    override func mouseDown(with event: NSEvent) {
        dragging = false
        offset = event.locationInWindow
    }
    private func move(_ event: NSEvent, ended: Bool) {
        guard let window, let offset else { return }
        let point = window.convertPoint(toScreen: event.locationInWindow)
        let origin = NSPoint(x: point.x - offset.x, y: point.y - offset.y)
        if !dragging && hypot(origin.x - window.frame.minX, origin.y - window.frame.minY) < 3 { return }
        dragging = true
        hovered = false
        onMove?(NSRect(origin: origin, size: window.frame.size), point, ended)
    }
    override func mouseDragged(with event: NSEvent) { move(event, ended: false) }
    override func mouseUp(with event: NSEvent) {
        guard offset != nil else { return }
        if dragging { move(event, ended: true) } else { performClick(nil) }
        offset = nil
        dragging = false
    }
    override func draw(_ dirtyRect: NSRect) {
        (hovered ? NSColor.labelColor : .secondaryLabelColor).setFill()
        let vertical = bounds.height < bounds.width
        for x in (vertical ? [-5, 0, 5] : [-2, 2]) {
            for y in (vertical ? [-2, 2] : [-5, 0, 5]) {
                NSBezierPath(ovalIn: NSRect(x: bounds.midX + CGFloat(x) - 1, y: bounds.midY + CGFloat(y) - 1, width: 2, height: 2)).fill()
            }
        }
    }
}

final class Bar: NSVisualEffectView {
    private var buttons: [AccountButton] = []
    private let separator = NSView()
    private let vertical: Bool
    var onMove: ((NSRect, NSPoint, Bool) -> Void)?
    override var isFlipped: Bool { true }
    var onSelect: ((Account) -> Void)?
    var selectedID: Int? {
        didSet { buttons.forEach { $0.selected = $0.account.id == selectedID } }
    }

    init(accounts: [Account], named: Bool, menu: NSMenu, vertical: Bool = false, portraits: Bool = true) {
        self.vertical = vertical
        super.init(frame: NSRect(x: 0, y: 0, width: 168, height: 38))
        material = .popover
        blendingMode = .behindWindow
        state = .active
        wantsLayer = true
        layer?.cornerRadius = 19
        layer?.masksToBounds = true
        self.menu = menu
        buttons = accounts.map {
            AccountButton(account: $0, named: named,
                          portrait: portraits ? NSImage(contentsOf: $0.avatarURL) : nil)
        }
        let rowWidth = buttons.map { $0.frame.width }.max() ?? 34
        let grip = Grip(frame: vertical ? NSRect(x: 2, y: 4, width: rowWidth, height: 18)
                                        : NSRect(x: 4, y: 2, width: 18, height: 34))
        grip.toolTip = "单击打开菜单，拖到屏幕边缘自动横排或竖排"
        grip.setAccessibilityLabel("切换栏菜单")
        grip.target = self
        grip.action = #selector(showMenu)
        grip.menu = menu
        grip.onMove = { [weak self] rect, point, ended in self?.onMove?(rect, point, ended) }
        addSubview(grip)
        var cursor = vertical ? grip.frame.maxY : grip.frame.maxX
        for (i, button) in buttons.enumerated() {
            if i == 1 {
                separator.frame = vertical
                    ? NSRect(x: 11, y: cursor + 2.5, width: rowWidth - 18, height: 1)
                    : NSRect(x: cursor + 2.5, y: 11, width: 1, height: 16)
                separator.wantsLayer = true
                addSubview(separator)
                cursor += 6
            }
            if vertical { button.setFrameSize(NSSize(width: rowWidth, height: 34)) }
            button.setFrameOrigin(vertical ? NSPoint(x: 2, y: cursor) : NSPoint(x: cursor, y: 2))
            button.target = self
            button.action = #selector(choose(_:))
            button.menu = menu
            addSubview(button)
            cursor += vertical ? 34 : button.frame.width
        }
        setFrameSize(vertical ? NSSize(width: rowWidth + 4, height: cursor + 4)
                              : NSSize(width: cursor + 4, height: 38))
        updateBorder()
    }
    required init?(coder: NSCoder) { fatalError() }
    @objc private func choose(_ sender: AccountButton) { onSelect?(sender.account) }
    @objc private func showMenu() {
        guard let menu else { return }
        var point = NSPoint(x: 4, y: bounds.maxY + 4)
        if let window, let screen = window.screen?.visibleFrame {
            if vertical {
                let right = window.frame.maxX + menu.size.width + 6 <= screen.maxX
                point = NSPoint(x: right ? bounds.maxX + 6 : -menu.size.width - 6, y: 0)
            } else if window.frame.minY - menu.size.height < screen.minY {
                point.y = -menu.size.height - 4
            }
        }
        menu.popUp(positioning: nil, at: point, in: self)
    }
    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        updateBorder()
        buttons.forEach { $0.needsDisplay = true }
    }
    private func updateBorder() {
        let dark = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        layer?.borderWidth = 0.5
        layer?.borderColor = (dark ? NSColor.white.withAlphaComponent(0.25)
                                   : NSColor.black.withAlphaComponent(0.16)).cgColor
        separator.layer?.backgroundColor = (dark ? NSColor.white : .black).withAlphaComponent(0.15).cgColor
    }
}
