import AppKit
import HerdrKit
import IslandCore
import XCTest
@testable import HerdrIsland

@MainActor
final class ContentEntryTests: XCTestCase {
    private func withStore(_ body: (IslandStore) throws -> Void) rethrows {
        let name = "island-content-entry-\(UUID())"
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }
        let store = IslandStore(initial: .demo, installer: HerdrInstaller(), factory: HerdrBackendFactory(),
            resolver: { throw BackendFailure(.other, "Not used") }, mainAgentStore: MainAgentStore(defaults: defaults))
        defer { store.stop() }
        try body(store)
    }

    func testServiceSelectionIsCappedContextWithoutDuplicatingItInThePrompt() throws {
        try withStore { store in
            let selected = "  " + String(repeating: "字", count: 4_100) + "  "
            XCTAssertTrue(store.receiveExternalContent(DeliveryContent(text: selected), at: .zero, selection: true))
            let composer = try XCTUnwrap(store.presentation.summon?.composer)
            XCTAssertEqual(composer.text, "")
            XCTAssertEqual(composer.selectionActions, SelectionAction.allCases)
            XCTAssertEqual(composer.contextSummary, "已选 4100 字")
            XCTAssertFalse(composer.hasWindow)
            XCTAssertFalse(composer.send.canSubmit)
        }
    }

    func testExternalContentReusesCardAndUnsentFilesSurviveCloseAndReopen() throws {
        try withStore { store in
            XCTAssertTrue(store.receiveExternalContent(DeliveryContent(paths: ["/tmp/notes.md"]), at: .zero))
            let id = try XCTUnwrap(store.presentation.summon?.composer.draftID)
            store.setSummonDraft("Keep this")
            XCTAssertTrue(store.receiveExternalContent(DeliveryContent(text: "more", paths: ["/tmp/image.png"]), at: .zero))
            XCTAssertEqual(store.presentation.summon?.composer.draftID, id)
            XCTAssertEqual(store.presentation.summon?.composer.text, "Keep this\nmore")
            store.closeSummon()
            XCTAssertTrue(store.receiveExternalContent(DeliveryContent(text: "next"), at: .zero))
            XCTAssertEqual(store.presentation.summon?.composer.text, "Keep this\nmore\nnext")
            XCTAssertEqual(store.presentation.summon?.composer.attachments.map(\.path), ["/tmp/notes.md", "/tmp/image.png"])
            XCTAssertNotEqual(store.presentation.summon?.composer.draftID, id)
        }
    }
}
