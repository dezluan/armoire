// A menu row drawn by hand so it can carry inline buttons (NSMenuItem itself
// can't). It draws the system-style highlight when the menu highlights it.
import AppKit

final class RowButton: NSButton {
    var onPress: (() -> Void)?

    /// An icon-only button, or a small pill with an icon and `title`.
    init(symbol: String, tip: String, title: String? = nil) {
        super.init(frame: .zero)
        image = NSImage(systemSymbolName: symbol, accessibilityDescription: tip)
        imageScaling = .scaleProportionallyDown
        toolTip = tip
        setAccessibilityLabel(tip)
        target = self
        action = #selector(fire)
        if let title {
            self.title = title
            imagePosition = .imageLeading
            bezelStyle = .inline
            controlSize = .small
            font = .systemFont(ofSize: NSFont.smallSystemFontSize, weight: .medium)
            sizeToFit()
            frame.size = NSSize(width: frame.width + 6, height: 18)
        } else {
            self.title = ""
            imagePosition = .imageOnly
            isBordered = false
            symbolConfiguration = .init(pointSize: 14, weight: .regular)
            frame.size = NSSize(width: 24, height: 22)
        }
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    @objc private func fire() { onPress?() }
}

final class MenuRowView: NSView {
    /// Width taken by everything except the title (status dot, icon, detail,
    /// two buttons and padding), used to size the menu to the longest title.
    static let chrome: CGFloat = 46 + 26 + 2 * 26 + 16

    var onClick: (() -> Void)?
    private var isOpen: Bool?
    private let label = NSTextField(labelWithString: "")
    private let detailLabel = NSTextField(labelWithString: "")
    private let buttons: [RowButton]

    /// `isOpen` nil means the row has no open/closed state (no status dot).
    init(title: String, detail: String, icon: NSImage?, isOpen: Bool?, buttons: [RowButton], width: CGFloat) {
        self.isOpen = isOpen
        self.buttons = buttons
        super.init(frame: NSRect(x: 0, y: 0, width: width, height: 26))
        autoresizingMask = [.width]

        let iconView = NSImageView(frame: NSRect(x: 22, y: 4, width: 18, height: 18))
        iconView.image = icon
        iconView.imageScaling = .scaleProportionallyUpOrDown
        addSubview(iconView)

        var right = width - 10
        for button in buttons.reversed() {
            right -= button.frame.width
            button.frame.origin = NSPoint(x: right, y: (26 - button.frame.height) / 2)
            button.autoresizingMask = [.minXMargin]
            addSubview(button)
            right -= 2
        }

        detailLabel.stringValue = detail
        detailLabel.font = .menuFont(ofSize: 0)
        detailLabel.alignment = .right
        detailLabel.sizeToFit()
        let detailWidth = detail.isEmpty ? 0 : detailLabel.frame.width
        detailLabel.frame = NSRect(x: right - 6 - detailWidth, y: (26 - detailLabel.frame.height) / 2,
                                   width: detailWidth, height: detailLabel.frame.height)
        detailLabel.autoresizingMask = [.minXMargin]
        addSubview(detailLabel)

        label.stringValue = title
        label.font = .menuFont(ofSize: 0)
        label.lineBreakMode = .byTruncatingTail
        label.sizeToFit()
        let labelRight = detailLabel.frame.minX - (detail.isEmpty ? 0 : 8)
        label.frame = NSRect(x: 46, y: (26 - label.frame.height) / 2,
                             width: max(40, labelRight - 46), height: label.frame.height)
        label.autoresizingMask = [.width]
        addSubview(label)

        setAccessibilityElement(true)
        setAccessibilityRole(.menuItem)
        setAccessibilityLabel(title)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    private var highlighted: Bool { enclosingMenuItem?.isHighlighted ?? false }

    func setOpen(_ open: Bool) {
        isOpen = open
        needsDisplay = true
    }

    override func viewWillDraw() {
        super.viewWillDraw()
        let on = highlighted
        label.textColor = on ? .selectedMenuItemTextColor : .labelColor
        detailLabel.textColor = on ? .selectedMenuItemTextColor : .tertiaryLabelColor
        for button in buttons {
            if button.isEnabled {
                button.contentTintColor = on ? .selectedMenuItemTextColor : .secondaryLabelColor
            } else {
                button.contentTintColor = on ? NSColor.selectedMenuItemTextColor.withAlphaComponent(0.35) : .quaternaryLabelColor
            }
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        if highlighted {
            NSColor.selectedContentBackgroundColor.setFill()
            NSBezierPath(roundedRect: bounds.insetBy(dx: 5, dy: 0), xRadius: 4, yRadius: 4).fill()
        }
        if isOpen == true {
            (highlighted ? NSColor.selectedMenuItemTextColor : NSColor.systemGreen).setFill()
            NSBezierPath(ovalIn: NSRect(x: 11, y: bounds.midY - 3, width: 6, height: 6)).fill()
        }
    }

    override func mouseUp(with event: NSEvent) {
        onClick?()
        dismissMenu()
    }

    /// Closes the whole menu, including any parent menus of a submenu.
    func dismissMenu() {
        var menu = enclosingMenuItem?.menu
        while let parent = menu?.supermenu { menu = parent }
        menu?.cancelTracking()
    }
}

/// A search field at the top of a menu. It takes the keyboard as soon as the
/// menu shows, so typing filters straight away.
final class MenuSearchView: NSView, NSSearchFieldDelegate {
    var onChange: ((String) -> Void)?
    var onSubmit: (() -> Void)?
    private let field = NSSearchField()

    init(width: CGFloat, placeholder: String) {
        super.init(frame: NSRect(x: 0, y: 0, width: width, height: 32))
        autoresizingMask = [.width]
        field.frame = NSRect(x: 14, y: 4, width: width - 28, height: 24)
        field.autoresizingMask = [.width]
        field.placeholderString = placeholder
        field.sendsSearchStringImmediately = true
        field.focusRingType = .none
        field.delegate = self
        field.target = self
        field.action = #selector(changed)
        addSubview(field)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard let window else { return }
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            window.makeFirstResponder(self.field)
        }
    }

    @objc private func changed() { onChange?(field.stringValue) }

    func controlTextDidChange(_ obj: Notification) { onChange?(field.stringValue) }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
        if selector == #selector(NSResponder.insertNewline(_:)) { onSubmit?(); return true }
        if selector == #selector(NSResponder.cancelOperation(_:)), !field.stringValue.isEmpty {
            field.stringValue = ""
            onChange?("")
            return true
        }
        return false
    }

    func dismissMenu() {
        var menu = enclosingMenuItem?.menu
        while let parent = menu?.supermenu { menu = parent }
        menu?.cancelTracking()
    }
}
