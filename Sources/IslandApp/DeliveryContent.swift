import AppKit
import UniformTypeIdentifiers

/// User-initiated imports only. File URLs stay references; raw images use the
/// terminal's bounded, private PNG cache. No clipboard polling or URL fetching.
struct DeliveryContent: Sendable {
    var text: String?
    var paths: [String] = []
    var warning: String?

    var isEmpty: Bool { text == nil && paths.isEmpty && warning == nil }

    static let dropTypes: [UTType] = [.fileURL, .image, .url, .utf8PlainText]
    static let pasteboardTypes: [NSPasteboard.PasteboardType] = [.fileURL, .png, .tiff, .URL, .string]

    static func read(_ pasteboard: NSPasteboard, directory: URL = TerminalPasteboard.imageDirectory) -> Self {
        if let urls = pasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL],
           !urls.isEmpty {
            return Self(paths: urls.map(\.path))
        }
        if let bytes = pasteboard.data(forType: .png) ?? pasteboard.data(forType: .tiff) {
            do { return Self(paths: [try TerminalPasteboard.stageImage(bytes, directory: directory).path]) }
            catch { return Self(warning: error.localizedDescription) }
        }
        let text = pasteboard.string(forType: .string) ?? pasteboard.string(forType: .URL)
        return Self(text: text.flatMap { $0.isEmpty ? nil : $0 })
    }

    static func supports(_ pasteboard: NSPasteboard) -> Bool {
        pasteboard.availableType(from: pasteboardTypes) != nil
    }

    static func load(
        _ providers: [NSItemProvider],
        directory: URL = TerminalPasteboard.imageDirectory,
        timeout: TimeInterval = 10
    ) async -> Self {
        var result = Self()
        let deadline = Date().addingTimeInterval(timeout)
        var texts: [String] = []
        var warnings: [String] = []
        // Only eight attachments can survive the policy merge. Bound provider
        // work too, including raw image staging, before that merge happens.
        for provider in providers.prefix(8) {
            do {
                if provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
                    let data = try await data(provider, type: UTType.fileURL.identifier, deadline: deadline)
                    guard let url = URL(dataRepresentation: data, relativeTo: nil), url.isFileURL else {
                        throw TerminalPasteboard.Failure("无法读取拖入的文件路径。")
                    }
                    result.paths.append(url.path)
                } else if let type = provider.registeredTypeIdentifiers.first(where: {
                    UTType($0)?.conforms(to: .image) == true
                }) {
                    let bytes = try await data(provider, type: type, deadline: deadline)
                    result.paths.append(try TerminalPasteboard.stageImage(bytes, directory: directory).path)
                } else if provider.canLoadObject(ofClass: NSString.self) {
                    let text: String = try await boundedLoad(deadline: deadline) { finish in
                        provider.loadObject(ofClass: NSString.self) { object, error in
                            if let text = object as? String { finish(.success(text)) }
                            else { finish(.failure(error ?? TerminalPasteboard.Failure("无法读取拖入的文字。"))) }
                        }
                    }
                    if !text.isEmpty { texts.append(text) }
                } else if provider.hasItemConformingToTypeIdentifier(UTType.url.identifier) {
                    let bytes = try await data(provider, type: UTType.url.identifier, deadline: deadline)
                    if let text = String(data: bytes, encoding: .utf8), !text.isEmpty { texts.append(text) }
                }
            } catch { warnings.append(error.localizedDescription) }
        }
        if providers.count > 8 { warnings.append("一次最多接收 8 项，已忽略 \(providers.count - 8) 项。") }
        result.text = texts.isEmpty ? nil : texts.joined(separator: "\n")
        result.warning = warnings.isEmpty ? nil : warnings.joined(separator: " ")
        return result
    }

    private static func data(_ provider: NSItemProvider, type: String, deadline: Date) async throws -> Data {
        try await boundedLoad(deadline: deadline) { finish in
            provider.loadDataRepresentation(forTypeIdentifier: type) { data, error in
                if let data { finish(.success(data)) }
                else { finish(.failure(error ?? TerminalPasteboard.Failure("无法读取附件。"))) }
            }
        }
    }

    /// Item providers may never reply. A single batch deadline restores Send
    /// even then, and the gate discards callbacks that arrive after timeout.
    private static func boundedLoad<Value>(
        deadline: Date,
        start: (@escaping (Result<Value, Error>) -> Void) -> Progress?
    ) async throws -> Value {
        guard deadline > Date() else { throw TerminalPasteboard.Failure("附件读取超时，请重新拖入或粘贴。") }
        return try await withCheckedThrowingContinuation { continuation in
            let reply = ProviderReply(continuation)
            let progress = start { reply.finish($0) }
            DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + max(0, deadline.timeIntervalSinceNow)) {
                if reply.finish(.failure(TerminalPasteboard.Failure("附件读取超时，请重新拖入或粘贴。"))) {
                    progress?.cancel()
                }
            }
        }
    }
}

private final class ProviderReply<Value>: @unchecked Sendable {
    private let lock = NSLock()
    private var continuation: CheckedContinuation<Value, Error>?

    init(_ continuation: CheckedContinuation<Value, Error>) { self.continuation = continuation }

    @discardableResult
    func finish(_ result: Result<Value, Error>) -> Bool {
        lock.lock()
        let pending = continuation
        continuation = nil
        lock.unlock()
        pending?.resume(with: result)
        return pending != nil
    }
}
