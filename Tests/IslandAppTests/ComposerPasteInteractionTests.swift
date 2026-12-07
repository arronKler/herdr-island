import AppKit
import IslandCore
import SwiftUI
import XCTest
@testable import HerdrIsland

@MainActor
final class ComposerPasteInteractionTests: XCTestCase {
    /// Window mounting can crash a GPU-less runner; ordinary CI leaves this
    /// off. This test sends Cmd-V through the real AppKit key-equivalent path.
    func testWindowPasteRoutesFilesAndImagesToAttachmentsAndTextToTheCursor() async throws {
        guard ProcessInfo.processInfo.environment["ISLAND_COMPOSER_WINDOW_TEST"] == "1" else {
            throw XCTSkip("Set ISLAND_COMPOSER_WINDOW_TEST=1 for the disposable composer window")
        }
        _ = NSApplication.shared
        let previousPolicy = NSApp.activationPolicy()
        NSApp.setActivationPolicy(.accessory)
        let previousApp = NSWorkspace.shared.frontmostApplication
        let pasteboard = NSPasteboard.general
        let saved = (pasteboard.pasteboardItems ?? []).map { item in
            Dictionary(uniqueKeysWithValues: item.types.compactMap { type in item.data(forType: type).map { (type, $0) } })
        }
        var ourChangeCount = pasteboard.changeCount
        var changedClipboard = false
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("composer-paste-\(UUID())")
        defer {
            if changedClipboard, pasteboard.changeCount == ourChangeCount {
                pasteboard.clearContents()
                pasteboard.writeObjects(saved.map { values in
                    let item = NSPasteboardItem()
                    for (type, data) in values { item.setData(data, forType: type) }
                    return item
                })
            }
            try? FileManager.default.removeItem(at: directory)
            previousApp?.activate(options: [])
            NSApp.setActivationPolicy(previousPolicy)
        }
        let composer = try XCTUnwrap(Fixtures.presentation(named: .summonNoContext).summon?.composer)
        let fileReceived = expectation(description: "file paste")
        let imageReceived = expectation(description: "image paste")
        let textReceived = expectation(description: "text paste")
        var imports: [DeliveryContent] = []
        var typed = ""
        var actions = IslandViewActions.noop
        actions.pasteDeliveryContent = { surface, id, content in
            XCTAssertEqual(surface, .summon)
            XCTAssertEqual(id, composer.draftID)
            imports.append(content)
            if imports.count == 1 { fileReceived.fulfill() }
            else { imageReceived.fulfill() }
        }
        actions.summonDraft = { text in
            typed = text
            if text.contains("literal paste") { textReceived.fulfill() }
        }
        let panel = IslandPanel(contentRect: NSRect(x: 100, y: 100, width: 392, height: 300))
        panel.handlePaste = { event in
            guard composer.isEditable else { return false }
            return ComposerPaste.claim(event, directory: directory) { content in
                actions.pasteDeliveryContent(composer.surface, composer.draftID, content)
            }
        }
        let hosting = NSHostingView(rootView: DeliveryComposerCard(composer: composer, actions: actions))
        panel.contentView = hosting
        panel.becomesKeyOnlyIfNeeded = false
        panel.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        defer { panel.orderOut(nil) }
        try await Task.sleep(for: .milliseconds(300))
        panel.makeKey()
        guard panel.isKeyWindow else {
            throw XCTSkip("WindowServer did not grant keyboard focus to the XCTest host; real Cmd-V cannot be verified here")
        }
        // The field editor arrives a run-loop turn after the panel takes key.
        for _ in 0..<40 where !(panel.firstResponder is NSTextView) {
            try await Task.sleep(for: .milliseconds(50))
        }
        XCTAssertNotNil(panel.firstResponder as? NSTextView, "The composer must own the field editor")

        func paste() throws {
            let event = try XCTUnwrap(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: .command,
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: panel.windowNumber,
                context: nil, characters: "v", charactersIgnoringModifiers: "v", isARepeat: false, keyCode: 9))
            NSApp.sendEvent(event)
        }

        changedClipboard = true
        pasteboard.clearContents()
        pasteboard.writeObjects([URL(fileURLWithPath: "/tmp/a b's.md") as NSURL])
        ourChangeCount = pasteboard.changeCount
        try paste()
        await fulfillment(of: [fileReceived], timeout: 2)
        XCTAssertEqual(imports.first?.paths, ["/tmp/a b's.md"])

        pasteboard.clearContents()
        pasteboard.setData(TerminalPasteboardTests.png(), forType: .png)
        ourChangeCount = pasteboard.changeCount
        try paste()
        await fulfillment(of: [imageReceived], timeout: 2)
        XCTAssertEqual(imports.count, 2)
        XCTAssertTrue(imports.last?.paths.first?.hasSuffix(".png") == true)

        pasteboard.clearContents()
        pasteboard.setString("literal paste", forType: .string)
        ourChangeCount = pasteboard.changeCount
        try paste()
        await fulfillment(of: [textReceived], timeout: 2)
        XCTAssertEqual(typed, "literal paste")
        XCTAssertEqual(imports.count, 2, "Plain text keeps the field editor's paste behavior")

        // The same missing menu breaks every other standard edit key, so the
        // panel forwards those too. Select all, copy, and cut must all work.
        let editor = try XCTUnwrap(panel.firstResponder as? NSTextView)
        func send(_ characters: String, _ code: UInt16) throws {
            NSApp.sendEvent(try XCTUnwrap(NSEvent.keyEvent(with: .keyDown, location: .zero,
                modifierFlags: .command, timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: panel.windowNumber, context: nil, characters: characters,
                charactersIgnoringModifiers: characters, isARepeat: false, keyCode: code)))
        }
        try send("a", 0)
        XCTAssertEqual(editor.selectedRange().length, editor.string.count, "⌘A selects the draft")
        pasteboard.clearContents()
        ourChangeCount = pasteboard.changeCount
        try send("c", 8)
        XCTAssertEqual(pasteboard.string(forType: .string), editor.string, "⌘C copies the draft")
        let beforeCut = editor.string
        try send("x", 7)
        XCTAssertNotEqual(editor.string, beforeCut, "⌘X cuts the draft")
        XCTAssertEqual(pasteboard.string(forType: .string), beforeCut, "⌘X leaves the text on the clipboard")
    }
}
