import AppKit

/// Standard text-editing keys inside an island panel. The app installs no
/// `NSApp.mainMenu`, so none of these have a menu route; the panel forwards the
/// matching responder action before the event falls on the field editor.
enum IslandEditKeys {
    static func forward(_ event: NSEvent, in window: NSWindow? = nil) -> Bool {
        guard event.type == .keyDown, !event.isARepeat,
              event.modifierFlags.intersection([.command, .shift, .option, .control]).contains(.command),
              event.modifierFlags.intersection([.option, .control]).isEmpty,
              let key = event.charactersIgnoringModifiers?.lowercased(),
              let selector = selector(for: key, shifting: event.modifierFlags.contains(.shift))
        else { return false }
        // Only a field editor owns these actions. A terminal, a button, or the
        // deck's own key monitor keeps its behavior.
        guard (window ?? NSApp?.keyWindow)?.firstResponder is NSTextView else { return false }
        return NSApp?.sendAction(selector, to: nil, from: nil) ?? false
    }

    private static func selector(for key: String, shifting: Bool) -> Selector? {
        // Cmd-Shift-letter is a different key equivalent, not a variant of
        // Cmd-letter. Only redo maps that way.
        switch (key, shifting) {
        case ("a", false): return #selector(NSText.selectAll(_:))
        case ("c", false): return #selector(NSText.copy(_:))
        case ("x", false): return #selector(NSText.cut(_:))
        case ("v", false): return #selector(NSText.paste(_:))
        case ("z", false): return Selector("undo:")
        case ("z", true): return Selector("redo:")
        default: return nil
        }
    }
}
