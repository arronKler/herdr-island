import XCTest
@testable import IslandCore

final class DeliveryImportTests: XCTestCase {
    private let now = TestClock.start

    private func state() -> IslandState {
        var state = IslandState()
        _ = state.apply(.snapshot(makeSnapshot(1, [makeAgent("w1:p1", .idle)])), at: now)
        _ = state.apply(.openSummon(target: nil, context: ContextLimits.context(selectedText: "Original selection"),
            at: .zero, cwd: "/tmp/project", kind: .claude), at: now)
        return state
    }

    private func composerFor(_ state: IslandState, _ surface: DeliverySurface) -> DeliveryComposerPresentation? {
        let p = presentation(of: state, at: now)
        switch surface {
        case .lock: return p.windowTask?.composer
        case .drop: return p.drop?.composer
        case .summon: return p.summon?.composer
        }
    }

    func testQuickActionsOnlyDraftAndDoNotReplaceUserText() throws {
        var state = state()
        XCTAssertEqual(presentation(of: state, at: now).summon?.composer.selectionActions, SelectionAction.allCases)
        let effects = state.apply(.applySelectionAction(.summon, .summarize), at: now)
        XCTAssertTrue(effects.isEmpty)
        XCTAssertEqual(state.summon?.delivery.text, SelectionAction.summarize.prompt)
        XCTAssertEqual(state.summon?.delivery.context.selectedText, "Original selection")
        XCTAssertEqual(presentation(of: state, at: now).summon?.composer.selectionActions, [])
        _ = state.apply(.applySelectionAction(.summon, .translate), at: now)
        XCTAssertEqual(state.summon?.delivery.text, SelectionAction.summarize.prompt)
    }

    func testImportAppendsLiteralTextDeduplicatesFilesAndShowsOverflow() throws {
        var state = state()
        let id = try XCTUnwrap(state.summon?.delivery.id)
        _ = state.apply(.setSummonDraft("Keep this"), at: now)
        _ = state.apply(.addDeliveryAttachments(.summon, ["/tmp/a"]), at: now)
        let paths = ["/tmp/a"] + (0..<9).map { "/tmp/file-\($0)" }
        _ = state.apply(.importDeliveryContent(.summon, draftID: id, text: "$(literal)\nsecond line", paths: paths, warning: nil), at: now)
        XCTAssertEqual(state.summon?.delivery.text, "Keep this\n$(literal)\nsecond line")
        XCTAssertEqual(state.summon?.delivery.attachments.count, 8)
        XCTAssertTrue(state.summon?.delivery.attachmentWarning?.contains("重复") == true)
        XCTAssertTrue(state.summon?.delivery.attachmentWarning?.contains("忽略 2") == true)
    }

    func testLateImportCannotReachReopenedCardOrSendingDraft() throws {
        var state = state()
        let oldID = try XCTUnwrap(state.summon?.delivery.id)
        _ = state.apply(.closeSummon, at: now)
        _ = state.apply(.openSummon(target: nil, context: .empty, at: .zero, cwd: "/tmp/project", kind: .claude), at: now)
        _ = state.apply(.importDeliveryContent(.summon, draftID: oldID, text: "Stale", paths: ["/tmp/stale"], warning: "Stale"), at: now)
        XCTAssertEqual(state.summon?.delivery.text, "")
        XCTAssertEqual(state.summon?.delivery.attachments, [])
        XCTAssertNil(state.summon?.delivery.attachmentWarning)
        let newID = try XCTUnwrap(state.summon?.delivery.id)
        _ = state.apply(.setSummonDraft("Send me"), at: now)
        _ = state.apply(.submitDelivery(.summon, name: "test"), at: now)
        _ = state.apply(.importDeliveryContent(.summon, draftID: newID, text: "Late", paths: ["/tmp/late"], warning: nil), at: now)
        XCTAssertEqual(state.summon?.delivery.text, "Send me")
        XCTAssertEqual(state.summon?.delivery.attachments, [])
    }

    func testSendWaitsForEveryImportAndDuplicateCallbacksDoNothing() throws {
        var state = state()
        _ = state.apply(.setSummonDraft("Review these"), at: now)
        let id = try XCTUnwrap(state.summon?.delivery.id)
        let first = UUID(), second = UUID()
        for token in [first, second] {
            _ = state.apply(.beginDeliveryImport(.summon, draftID: id, importID: token), at: now)
        }
        XCTAssertFalse(presentation(of: state, at: now).summon?.composer.send.canSubmit ?? true)
        XCTAssertEqual(presentation(of: state, at: now).summon?.composer.send.title, "读取附件…")
        XCTAssertTrue(state.apply(.submitDelivery(.summon, name: "test"), at: now).isEmpty)
        _ = state.apply(.importDeliveryContent(.summon, draftID: id, importID: first,
            text: nil, paths: ["/tmp/first"], warning: nil), at: now)
        XCTAssertFalse(presentation(of: state, at: now).summon?.composer.send.canSubmit ?? true)
        _ = state.apply(.importDeliveryContent(.summon, draftID: id, importID: first,
            text: "Duplicate", paths: ["/tmp/duplicate"], warning: nil), at: now)
        _ = state.apply(.importDeliveryContent(.summon, draftID: id, importID: second,
            text: nil, paths: [], warning: "读取超时"), at: now)
        XCTAssertTrue(presentation(of: state, at: now).summon?.composer.send.canSubmit ?? false)
        XCTAssertEqual(state.summon?.delivery.text, "Review these")
        XCTAssertEqual(state.summon?.delivery.attachments.map(\.path), ["/tmp/first"])
        XCTAssertEqual(state.summon?.delivery.attachmentWarning, "读取超时")
    }

    func testImportAndQuickActionsShareThePolicyAcrossAllSurfaces() throws {
        for surface in [DeliverySurface.lock, .drop, .summon] {
            var state = state()
            if surface == .lock {
                _ = state.apply(.lockWindow(WindowTarget(windowID: 1, ownerPID: 2, appName: "Test", title: "Test", bounds: .zero), kind: .claude, cwd: "/tmp"), at: now)
            } else if surface == .drop {
                _ = state.apply(.beginDrop(cwd: "/tmp", kind: .claude, branch: ""), at: now)
                _ = state.apply(.endDrop, at: now)
            }
            let composer = try XCTUnwrap(composerFor(state, surface))
            _ = state.apply(.importDeliveryContent(surface, draftID: composer.draftID, text: "Hello", paths: ["/tmp/a"], warning: nil), at: now)
            let imported = try XCTUnwrap(composerFor(state, surface))
            XCTAssertEqual(imported.text, "Hello")
            XCTAssertEqual(imported.attachments.map(\.path), ["/tmp/a"])
            XCTAssertTrue(imported.send.canSubmit)
        }
    }

    func testFileOnlyDropRecoversAttachmentsAfterClosing() {
        var state = state()
        _ = state.apply(.beginDrop(cwd: "/tmp", kind: .claude, branch: "branch"), at: now)
        _ = state.apply(.endDrop, at: now)
        _ = state.apply(.addDeliveryAttachments(.drop, ["/tmp/notes.md"]), at: now)
        _ = state.apply(.closeDropComposer, at: now)
        XCTAssertNil(state.drop)
        _ = state.apply(.beginDrop(cwd: "/other", kind: .codex, branch: "other"), at: now)
        XCTAssertEqual(state.drop?.delivery.attachments.map(\.path), ["/tmp/notes.md"])
        XCTAssertEqual(state.drop?.delivery.text, "")
        XCTAssertEqual(state.drop?.delivery.cwd, "/tmp")
    }
}
