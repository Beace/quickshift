import AppKit
import SwiftUI

struct SearchInputField: NSViewRepresentable {
    @Binding var text: String
    var placeholder: String
    var focusRequestToken: Int
    var cursorColor: NSColor
    var onMoveUp: () -> Void
    var onMoveDown: () -> Void
    var onSubmit: () -> Void
    var onRevealInFinder: () -> Void
    var onCancel: () -> Void
    var onRefresh: () -> Void
    var onCopyPath: () -> Void
    var onCycleTheme: () -> Void
    var onQuickLaunch: (Int) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeNSView(context: Context) -> NSTextField {
        let field = SpotlightTextField()
        field.delegate = context.coordinator
        field.isBordered = false
        field.isBezeled = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.backgroundColor = .clear
        field.font = NSFont.systemFont(ofSize: 22, weight: .regular)
        field.textColor = .labelColor
        field.placeholderAttributedString = NSAttributedString(
            string: placeholder,
            attributes: [
                .font: NSFont.systemFont(ofSize: 22, weight: .regular),
                .foregroundColor: NSColor.placeholderTextColor,
            ]
        )
        field.usesSingleLineMode = true
        field.cell?.wraps = false
        field.cell?.isScrollable = true
        field.lineBreakMode = .byTruncatingTail
        field.stringValue = text
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        field.setContentHuggingPriority(.defaultLow, for: .horizontal)
        context.coordinator.textField = field
        return field
    }

    func updateNSView(_ nsView: NSTextField, context: Context) {
        context.coordinator.parent = self

        let hasMarkedText = (nsView.currentEditor() as? NSTextView)?.hasMarkedText() ?? false
        if !hasMarkedText && nsView.stringValue != text {
            nsView.stringValue = text
            if let editor = nsView.currentEditor() {
                let end = nsView.stringValue.utf16.count
                editor.selectedRange = NSRange(location: end, length: 0)
            }
        }

        if nsView.placeholderAttributedString?.string != placeholder {
            nsView.placeholderAttributedString = NSAttributedString(
                string: placeholder,
                attributes: [
                    .font: NSFont.systemFont(ofSize: 22, weight: .regular),
                    .foregroundColor: NSColor.placeholderTextColor,
                ]
            )
        }

        if let editor = nsView.currentEditor() as? NSTextView {
            editor.insertionPointColor = cursorColor
        }

        if context.coordinator.lastFocusToken != focusRequestToken {
            context.coordinator.lastFocusToken = focusRequestToken
            DispatchQueue.main.async { [weak nsView, cursorColor] in
                guard let nsView, let window = nsView.window else { return }
                window.makeFirstResponder(nsView)
                if let editor = nsView.currentEditor() as? NSTextView {
                    editor.insertionPointColor = cursorColor
                    let end = nsView.stringValue.utf16.count
                    editor.selectedRange = NSRange(location: end, length: 0)
                }
            }
        }
    }

    final class Coordinator: NSObject, NSTextFieldDelegate {
        var parent: SearchInputField
        weak var textField: NSTextField?
        var lastFocusToken: Int = -1

        init(parent: SearchInputField) {
            self.parent = parent
        }

        func controlTextDidBeginEditing(_ obj: Notification) {
            if let field = obj.object as? NSTextField,
               let editor = field.currentEditor() as? NSTextView {
                editor.insertionPointColor = parent.cursorColor
            }
        }

        func controlTextDidChange(_ obj: Notification) {
            guard let field = obj.object as? NSTextField else { return }
            let newValue = field.stringValue
            if parent.text != newValue {
                parent.text = newValue
            }
        }

        func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
            // Preserve Chinese/Japanese IME candidate navigation and commit behavior.
            if textView.hasMarkedText() {
                return false
            }

            switch commandSelector {
            case #selector(NSResponder.moveUp(_:)):
                parent.onMoveUp()
                return true
            case #selector(NSResponder.moveDown(_:)):
                parent.onMoveDown()
                return true
            case #selector(NSResponder.insertNewline(_:)),
                 #selector(NSResponder.insertNewlineIgnoringFieldEditor(_:)):
                if let flags = NSApp.currentEvent?.modifierFlags.intersection(.deviceIndependentFlagsMask),
                   flags.contains(.command) {
                    parent.onRevealInFinder()
                } else {
                    parent.onSubmit()
                }
                return true
            case #selector(NSResponder.cancelOperation(_:)):
                parent.onCancel()
                return true
            default:
                return false
            }
        }
    }
}

private final class SpotlightTextField: NSTextField {
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard let editor = currentEditor() as? NSTextView, !editor.hasMarkedText() else {
            return super.performKeyEquivalent(with: event)
        }

        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        let chars = event.charactersIgnoringModifiers?.lowercased() ?? ""

        // Emacs Ctrl+N / Ctrl+P navigation
        if flags == .control {
            if chars == "n" {
                (delegate as? SearchInputField.Coordinator)?.parent.onMoveDown()
                return true
            }
            if chars == "p" {
                (delegate as? SearchInputField.Coordinator)?.parent.onMoveUp()
                return true
            }
        }

        // Cmd+Return reveals in Finder
        if flags == .command && (event.keyCode == 36 || event.keyCode == 76) {
            (delegate as? SearchInputField.Coordinator)?.parent.onRevealInFinder()
            return true
        }

        // Cmd+R refreshes application list
        if flags == .command && chars == "r" {
            (delegate as? SearchInputField.Coordinator)?.parent.onRefresh()
            return true
        }

        // Cmd+T cycles through ZXMOTO / WSBK themes live
        if flags == .command && chars == "t" {
            (delegate as? SearchInputField.Coordinator)?.parent.onCycleTheme()
            return true
        }

        // Cmd+Shift+C copies app path without breaking Cmd+C for text editing
        if flags == [.command, .shift] && chars == "c" {
            (delegate as? SearchInputField.Coordinator)?.parent.onCopyPath()
            return true
        }

        // Cmd+1..Cmd+9 quick launch
        if flags == .command, chars.count == 1, let digit = Int(chars), (1...9).contains(digit) {
            (delegate as? SearchInputField.Coordinator)?.parent.onQuickLaunch(digit)
            return true
        }

        return super.performKeyEquivalent(with: event)
    }
}
