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
    private var down: NSEvent?
    override func resetCursorRects() { addCursorRect(bounds, cursor: .openHand) }
    override func mouseDown(with event: NSEvent) { down = event }
    override func mouseDragged(with event: NSEvent) {
        guard let start = down else { return }
        down = nil
        hovered = false
        window?.performDrag(with: start)
    }
    override func mouseUp(with event: NSEvent) {
        guard down != nil else { return }
        down = nil
        performClick(nil)
    }
    override func draw(_ dirtyRect: NSRect) {
        (hovered ? NSColor.labelColor : .secondaryLabelColor).setFill()
        for x in [8, 12] {
            for y in [12, 17, 22] {
                NSBezierPath(ovalIn: NSRect(x: x - 1, y: y - 1, width: 2, height: 2)).fill()
            }
        }
    }
}

final class Bar: NSVisualEffectView {
    private var buttons: [AccountButton] = []
    private let separator = NSView()
    var onSelect: ((Account) -> Void)?
    var selectedID: Int? {
        didSet { buttons.forEach { $0.selected = $0.account.id == selectedID } }
    }

    init(accounts: [Account], named: Bool, menu: NSMenu, portraits: Bool = true) {
        super.init(frame: NSRect(x: 0, y: 0, width: 168, height: 38))
        material = .popover
        blendingMode = .behindWindow
        state = .active
        wantsLayer = true
        layer?.cornerRadius = 19
        layer?.masksToBounds = true
        self.menu = menu
        let grip = Grip(frame: NSRect(x: 4, y: 2, width: 18, height: 34))
        grip.toolTip = "拖动调整位置，单击打开菜单"
        grip.setAccessibilityLabel("切换栏菜单")
        grip.target = self
        grip.action = #selector(showMenu)
        grip.menu = menu
        addSubview(grip)
        var x = grip.frame.maxX
        for (i, row) in accounts.enumerated() {
            if i == 1 {
                separator.frame = NSRect(x: x + 2.5, y: 11, width: 1, height: 16)
                separator.wantsLayer = true
                addSubview(separator)
                x += 6
            }
            let button = AccountButton(account: row, named: named,
                                       portrait: portraits ? NSImage(contentsOf: row.avatarURL) : nil)
            button.setFrameOrigin(NSPoint(x: x, y: 2))
            button.target = self
            button.action = #selector(choose(_:))
            button.menu = menu
            buttons.append(button)
            addSubview(button)
            x = button.frame.maxX
        }
        setFrameSize(NSSize(width: x + 4, height: 38))
        updateBorder()
    }
    required init?(coder: NSCoder) { fatalError() }
    @objc private func choose(_ sender: AccountButton) { onSelect?(sender.account) }
    @objc private func showMenu() {
        menu?.popUp(positioning: nil, at: NSPoint(x: 4, y: isFlipped ? bounds.maxY + 4 : -4), in: self)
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
