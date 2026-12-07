import AppKit

/// ⌘V inside an island panel. The app installs no `NSApp.mainMenu`, so a key
/// equivalent has no menu route and SwiftUI's `.onPasteCommand` never fires.
/// The panel claims the event before the field editor sees it: a file or image
/// belongs to the open draft, and plain text goes back through the responder
/// chain so the field editor keeps its own cursor and selection behavior.
enum ComposerPaste {
    static func claim(
        _ event: NSEvent,
        pasteboard: NSPasteboard = .general,
        directory: URL = TerminalPasteboard.imageDirectory,
        importContent: (DeliveryContent) -> Void
    ) -> Bool {
        guard isPaste(event) else { return false }
        let content = DeliveryContent.read(pasteboard, directory: directory)
        guard !content.paths.isEmpty || content.warning != nil else { return pasteText() }
        importContent(content)
        return true
    }

    /// The fallback for a panel with no open draft: plain text still pastes.
    static func pasteText() -> Bool {
        // No app instance means no responder chain to paste into.
        guard let app = NSApp else { return false }
        return app.sendAction(#selector(NSText.paste(_:)), to: nil, from: nil)
    }

    static func isPaste(_ event: NSEvent) -> Bool {
        event.type == .keyDown && !event.isARepeat
            && event.modifierFlags.intersection([.command, .shift, .option, .control]) == .command
            && event.charactersIgnoringModifiers?.lowercased() == "v"
    }
}
