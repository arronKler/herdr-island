import AppKit
import UniformTypeIdentifiers
import XCTest
@testable import HerdrIsland

@MainActor
final class DeliveryContentTests: XCTestCase {
    func testClipboardPriorityKeepsFilesAsReferencesAndTextLiteral() throws {
        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }
        pasteboard.writeObjects([URL(fileURLWithPath: "/tmp/a b's.png") as NSURL])
        pasteboard.setData(TerminalPasteboardTests.png(), forType: .png)
        pasteboard.setString("Do not treat a file as its label", forType: .string)
        let content = DeliveryContent.read(pasteboard)
        XCTAssertEqual(content.paths, ["/tmp/a b's.png"])
        XCTAssertNil(content.text)
        pasteboard.clearContents()
        pasteboard.setString("$(literal)\n中文", forType: .string)
        XCTAssertEqual(DeliveryContent.read(pasteboard).text, "$(literal)\n中文")
    }

    func testRawImageIsPrivateAndInvalidImageReportsFailure() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("delivery-import-\(UUID())")
        defer { try? FileManager.default.removeItem(at: directory) }
        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }
        pasteboard.setData(TerminalPasteboardTests.png(), forType: .png)
        let path = try XCTUnwrap(DeliveryContent.read(pasteboard, directory: directory).paths.first)
        XCTAssertTrue(FileManager.default.fileExists(atPath: path))
        XCTAssertEqual((try FileManager.default.attributesOfItem(atPath: path)[.posixPermissions] as? NSNumber)?.intValue, 0o600)
        pasteboard.setData(Data("invalid".utf8), forType: .png)
        pasteboard.setString("Should not replace a broken image", forType: .string)
        let invalid = DeliveryContent.read(pasteboard, directory: directory)
        XCTAssertNil(invalid.text)
        XCTAssertTrue(invalid.paths.isEmpty)
        XCTAssertNotNil(invalid.warning)
    }

    func testProvidersImportFileImageAndTextInOrderWithoutFetchingLinks() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("delivery-providers-\(UUID())")
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = NSItemProvider()
        // Finder supplies a URL representation even when the file has no bytes here.
        file.registerDataRepresentation(forTypeIdentifier: UTType.fileURL.identifier, visibility: .all) { completion in
            completion(URL(fileURLWithPath: "/tmp/test.txt").dataRepresentation, nil)
            return nil
        }
        let image = NSItemProvider(item: TerminalPasteboardTests.png() as NSData, typeIdentifier: UTType.png.identifier)
        let text = NSItemProvider(object: "https://example.com/unchanged?x=1" as NSString)
        let content = await DeliveryContent.load([file, image, text], directory: directory)
        XCTAssertEqual(content.paths.first, "/tmp/test.txt")
        XCTAssertEqual(content.paths.count, 2)
        XCTAssertEqual(content.text, "https://example.com/unchanged?x=1")
        XCTAssertNil(content.warning)
    }

    func testUnresponsiveProviderTimesOutAndLateCallbackCannotResumeTwice() async {
        let provider = NSItemProvider()
        provider.registerDataRepresentation(forTypeIdentifier: UTType.fileURL.identifier, visibility: .all) { completion in
            DispatchQueue.global().asyncAfter(deadline: .now() + 0.05) {
                completion(URL(fileURLWithPath: "/tmp/late").dataRepresentation, nil)
            }
            return Progress(totalUnitCount: 1)
        }
        let result = await DeliveryContent.load([provider], timeout: 0.01)
        XCTAssertTrue(result.paths.isEmpty)
        XCTAssertTrue(result.warning?.contains("超时") == true)
        // Give the late callback an opportunity to expose a double resume.
        try? await Task.sleep(for: .milliseconds(80))
    }
}
