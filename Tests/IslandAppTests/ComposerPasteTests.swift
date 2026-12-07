import AppKit
import XCTest
@testable import HerdrIsland

@MainActor
final class ComposerPasteTests: XCTestCase {
    private func event(_ characters: String, _ flags: NSEvent.ModifierFlags) throws -> NSEvent {
        try XCTUnwrap(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: flags,
            timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: 0, context: nil,
            characters: characters, charactersIgnoringModifiers: characters,
            isARepeat: false, keyCode: 9))
    }

    func testOnlyPlainCommandVIsClaimed() throws {
        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }
        pasteboard.setString("text", forType: .string)
        var imported: [DeliveryContent] = []
        let claim = { (event: NSEvent) in
            ComposerPaste.claim(event, pasteboard: pasteboard) { imported.append($0) }
        }
        XCTAssertFalse(try claim(event("v", [.command, .shift])))
        XCTAssertFalse(try claim(event("c", [.command])))
        XCTAssertFalse(try claim(event("v", [])))
        XCTAssertTrue(imported.isEmpty)
    }

    func testFileAndImagePasteBecomeAttachmentsAndTextStaysWithTheFieldEditor() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("composer-paste-\(UUID())")
        defer { try? FileManager.default.removeItem(at: directory) }
        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }
        var imported: [DeliveryContent] = []
        let claim = { (event: NSEvent) in
            ComposerPaste.claim(event, pasteboard: pasteboard, directory: directory) { imported.append($0) }
        }

        pasteboard.writeObjects([URL(fileURLWithPath: "/tmp/a b's.md") as NSURL])
        XCTAssertTrue(try claim(event("v", [.command])))
        XCTAssertEqual(imported.last?.paths, ["/tmp/a b's.md"])

        pasteboard.clearContents()
        pasteboard.setData(TerminalPasteboardTests.png(), forType: .png)
        XCTAssertTrue(try claim(event("v", [.command])))
        XCTAssertTrue(imported.last?.paths.first?.hasSuffix(".png") == true)

        // Plain text is not claimed: the field editor's own paste keeps the cursor.
        pasteboard.clearContents()
        pasteboard.setString("literal", forType: .string)
        _ = try claim(event("v", [.command]))
        XCTAssertEqual(imported.count, 2)
    }
}
