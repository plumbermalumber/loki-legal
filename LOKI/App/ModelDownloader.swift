import Foundation
import UIKit
import UserNotifications

/// Downloads a model's files with iOS's background downloader, so the download keeps going when
/// the member leaves LOKI, locks the iPhone or switches apps. (Swiping LOKI away in the app
/// switcher still stops it; that's an iOS rule.)
///
/// Each file of the pinned version is fetched straight into the model's folder. Nothing is
/// loaded or run here: once every file has arrived, PrivateBrain checks them against LOKI's
/// checksums, and the model is loaded the first time Theodore is asked something.
final class ModelDownloader: NSObject, URLSessionDownloadDelegate, @unchecked Sendable {
    static let shared = ModelDownloader()
    static let identifier = "com.plumbermalumber.loki.models"

    /// Set by the app delegate when iOS wakes LOKI to finish background downloads.
    nonisolated(unsafe) static var backgroundCompletion: (() -> Void)?

    private let lock = NSLock()
    /// Bytes written and expected, per task.
    private var written: [Int: Int64] = [:]
    private var expected: [Int: Int64] = [:]
    /// Files that failed for each option in this round.
    private var failed: Set<String> = []

    private lazy var session: URLSession = {
        let config = URLSessionConfiguration.background(withIdentifier: Self.identifier)
        config.isDiscretionary = false
        config.sessionSendsLaunchEvents = true
        config.allowsExpensiveNetworkAccess = true
        config.allowsConstrainedNetworkAccess = false
        config.timeoutIntervalForResource = 60 * 60 * 24
        return URLSession(configuration: config, delegate: self, delegateQueue: nil)
    }()

    /// Reconnects to downloads that kept running while LOKI was closed. Calls back on the main
    /// actor with the ids of options still downloading.
    func restore(_ done: @escaping @MainActor ([String]) -> Void) {
        session.getAllTasks { tasks in
            let ids = Set(tasks.filter { $0.state == .running || $0.state == .suspended }
                .compactMap { $0.taskDescription?.split(separator: "|").first.map(String.init) })
            Task { @MainActor in done(Array(ids)) }
        }
    }

    /// Starts fetching every file of an option that isn't already on disk.
    func start(_ option: PrivateBrain.Option) {
        let folder = PrivateModelFiles.snapshot(option)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        lock.lock(); failed.remove(option.id); lock.unlock()
        var started = 0
        for name in option.checksums.keys.sorted() {
            let target = folder.appendingPathComponent(name)
            if FileManager.default.fileExists(atPath: target.path) { continue }
            guard let url = URL(string: "https://huggingface.co/\(option.repo)/resolve/\(option.revision)/\(name)") else { continue }
            let task = session.downloadTask(with: url)
            task.taskDescription = "\(option.id)|\(name)"
            task.resume()
            started += 1
        }
        if started == 0 {
            // Everything is already here: go straight to checking.
            Task { @MainActor in PrivateBrain.shared.filesArrived(option.id, ok: true) }
        }
    }

    func cancel(_ optionID: String) {
        session.getAllTasks { tasks in
            for t in tasks where t.taskDescription?.hasPrefix(optionID + "|") == true { t.cancel() }
        }
    }

    // MARK: Delegate (runs on the session's own queue)

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didWriteData bytesWritten: Int64,
                    totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64) {
        guard let id = option(of: downloadTask) else { return }
        lock.lock()
        written[downloadTask.taskIdentifier] = totalBytesWritten
        if totalBytesExpectedToWrite > 0 { expected[downloadTask.taskIdentifier] = totalBytesExpectedToWrite }
        lock.unlock()
        report(id)
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        guard let parts = downloadTask.taskDescription?.split(separator: "|"), parts.count == 2,
              let option = PrivateBrain.Option.all.first(where: { $0.id == parts[0] }) else { return }
        let status = (downloadTask.response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else {
            lock.lock(); failed.insert(option.id); lock.unlock()
            return
        }
        // The temporary file is deleted as soon as this returns, so move it now.
        let target = PrivateModelFiles.snapshot(option).appendingPathComponent(String(parts[1]))
        try? FileManager.default.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? FileManager.default.removeItem(at: target)
        do {
            try FileManager.default.moveItem(at: location, to: target)
        } catch {
            lock.lock(); failed.insert(option.id); lock.unlock()
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard let id = option(of: task) else { return }
        if let error = error as? URLError, error.code == .cancelled { return }
        lock.lock()
        if error != nil { failed.insert(id) }
        lock.unlock()
        session.getAllTasks { [weak self] tasks in
            guard let self else { return }
            let stillGoing = tasks.contains { $0.taskDescription?.hasPrefix(id + "|") == true && $0.state == .running }
            guard !stillGoing else { return }
            self.lock.lock()
            let ok = !self.failed.contains(id)
            self.failed.remove(id)
            self.written.removeAll(); self.expected.removeAll()
            self.lock.unlock()
            Task { @MainActor in PrivateBrain.shared.filesArrived(id, ok: ok) }
        }
    }

    func urlSessionDidFinishEvents(forBackgroundURLSession session: URLSession) {
        DispatchQueue.main.async {
            Self.backgroundCompletion?()
            Self.backgroundCompletion = nil
        }
    }

    // MARK: Helpers

    private func option(of task: URLSessionTask) -> String? {
        task.taskDescription?.split(separator: "|").first.map(String.init)
    }

    private var lastReport = Date.distantPast

    private func report(_ id: String) {
        lock.lock()
        // At most a few updates a second, so the screen stays smooth.
        guard Date().timeIntervalSince(lastReport) > 0.25 else { lock.unlock(); return }
        lastReport = Date()
        let done = written.values.reduce(0, +)
        let known = expected.values.reduce(0, +)
        lock.unlock()
        let estimate = Int64((PrivateBrain.Option.all.first { $0.id == id }?.gigabytes ?? 1) * 1_000_000_000)
        let fraction = min(0.99, Double(done) / Double(max(known, estimate, 1)))
        Task { @MainActor in PrivateBrain.shared.downloadProgress(id, fraction) }
    }

    /// A quiet notice when a model finishes while LOKI isn't on screen.
    static func notifyReady(_ name: String) {
        let content = UNMutableNotificationContent()
        content.title = "\(name) is ready"
        content.body = "Theodore can now think with it, right on your iPhone."
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "loki.model.ready", content: content, trigger: nil))
    }
}
