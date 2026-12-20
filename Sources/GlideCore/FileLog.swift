import Foundation

/// Rotating on-disk log. One 8 MB file plus two archives, written off the main
/// thread so it never costs a frame.
public final class FileLog {
    public static let shared = FileLog()

    public let directory: URL
    public var isEnabled = true

    private let queue = DispatchQueue(label: "com.glide.app.filelog", qos: .utility)
    private let maxBytes = 8 * 1024 * 1024
    private let archives = 2
    private var handle: FileHandle?
    private var size = 0

    private init() {
        let library = FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask)[0]
        directory = library.appendingPathComponent("Logs/Glide", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        open()
    }

    public var currentURL: URL { directory.appendingPathComponent("glide.log") }

    // MARK: Writing

    public func write(_ line: String) {
        guard isEnabled else { return }
        queue.async { [weak self] in
            guard let self, let data = (line + "\n").data(using: .utf8) else { return }
            if self.handle == nil { self.open() }
            self.handle?.write(data)
            self.size += data.count
            if self.size >= self.maxBytes { self.rotate() }
        }
    }

    /// Blocks until everything queued is on disk. Call before quitting.
    public func flush() {
        queue.sync {}
    }

    // MARK: Files

    private func open() {
        if !FileManager.default.fileExists(atPath: currentURL.path) {
            FileManager.default.createFile(atPath: currentURL.path, contents: nil)
        }
        handle = try? FileHandle(forWritingTo: currentURL)
        handle?.seekToEndOfFile()
        size = (try? FileManager.default.attributesOfItem(atPath: currentURL.path)[.size] as? Int) ?? 0
    }

    private func rotate() {
        try? handle?.close()
        handle = nil

        let manager = FileManager.default
        for index in stride(from: archives, through: 1, by: -1) {
            let destination = directory.appendingPathComponent("glide.\(index).log")
            let source = index == 1
                ? currentURL
                : directory.appendingPathComponent("glide.\(index - 1).log")
            guard manager.fileExists(atPath: source.path) else { continue }
            try? manager.removeItem(at: destination)
            try? manager.moveItem(at: source, to: destination)
        }
        FileManager.default.createFile(atPath: currentURL.path, contents: nil)
        open()
    }
}
