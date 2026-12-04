import Foundation

/// Private things LOKI keeps on this iPhone (drafts, revisions, Theodore chats, ideas waiting
/// to upload) live here, never in UserDefaults.
///
/// - Each item is its own file in LOKI's private Application Support folder.
/// - Files use iOS Data Protection: encrypted with a key tied to the passcode, unreadable while
///   the iPhone is locked (ideas waiting to upload stay readable after the first unlock, so a
///   Watch idea can still be saved in the background).
/// - The folder is left out of iCloud and computer backups, so it never leaves this iPhone.
/// - Reads come from memory after the first time and writes happen off the main thread, so
///   typing stays smooth.
enum Vault {
    enum Protection { case locked, afterFirstUnlock }

    private static let queue = DispatchQueue(label: "loki.vault", qos: .utility)
    /// nil inside means "removed, file not deleted yet".
    nonisolated(unsafe) private static var cache: [String: Data?] = [:]
    private static let lock = NSLock()

    static let folder: URL = {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        var url = base.appendingPathComponent("Vault", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true,
                                                 attributes: [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication])
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? url.setResourceValues(values)
        return url
    }()

    private static func file(_ key: String) -> URL {
        let safe = key.map { $0.isLetter || $0.isNumber || $0 == "." || $0 == "-" ? $0 : "_" }
        return folder.appendingPathComponent(String(safe))
    }

    static func data(_ key: String) -> Data? {
        lock.lock()
        if let hit = cache[key] { lock.unlock(); return hit }
        lock.unlock()
        migrate(key)
        guard let data = try? Data(contentsOf: file(key)) else { return nil }
        lock.lock(); cache[key] = .some(data); lock.unlock()
        return data
    }

    nonisolated(unsafe) private static var scheduled: Set<String> = []
    nonisolated(unsafe) private static var protections: [String: Protection] = [:]

    /// Saves right away in memory. The file is written a moment later, once typing pauses,
    /// so a burst of keystrokes becomes one write.
    static func set(_ data: Data?, _ key: String, protection: Protection = .locked) {
        lock.lock()
        cache[key] = .some(data)
        protections[key] = protection
        let first = scheduled.insert(key).inserted
        lock.unlock()
        guard first else { return }
        queue.asyncAfter(deadline: .now() + 0.4) { Vault.write(key) }
    }

    /// Runs on the queue: writes the latest value for a key, if it's still waiting.
    private static func write(_ key: String) {
        lock.lock()
        guard scheduled.remove(key) != nil else { lock.unlock(); return }
        let latest = cache[key] ?? nil
        let protection = protections[key] ?? .locked
        lock.unlock()
        let url = file(key)
        guard let latest else { try? FileManager.default.removeItem(at: url); return }
        try? latest.write(to: url, options: [.atomic,
                                             protection == .locked ? .completeFileProtection
                                                                   : .completeFileProtectionUntilFirstUserAuthentication])
    }

    /// Writes everything waiting now. Called when LOKI leaves the screen.
    static func flush() {
        queue.sync {
            lock.lock(); let keys = scheduled; lock.unlock()
            keys.forEach(Vault.write)
        }
    }

    static func load<T: Decodable>(_ type: T.Type, _ key: String) -> T? {
        data(key).flatMap { try? JSONDecoder().decode(T.self, from: $0) }
    }

    static func save<T: Encodable>(_ value: T, _ key: String, protection: Protection = .locked) {
        set(try? JSONEncoder().encode(value), key, protection: protection)
    }

    static func remove(_ key: String) { set(nil, key) }

    /// Signing out or leaving LOKI wipes every private file on this iPhone.
    static func wipe(keepingPending: Bool = false) {
        lock.lock(); cache.removeAll(); lock.unlock()
        queue.sync {
            let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
            for f in files where !(keepingPending && f.lastPathComponent == "loki.pendingIdeas") {
                try? FileManager.default.removeItem(at: f)
            }
        }
        // Anything left from older versions.
        let d = UserDefaults.standard
        for key in d.dictionaryRepresentation().keys where key.hasPrefix("loki.draft") || key.hasPrefix("loki.revision.") || key.hasPrefix("loki.theodore.") {
            d.removeObject(forKey: key)
        }
    }

    /// Older versions kept these in UserDefaults. Move them once, then erase the old copy.
    private static func migrate(_ key: String) {
        let d = UserDefaults.standard
        guard let old = d.data(forKey: key) else { return }
        let url = file(key)
        if !FileManager.default.fileExists(atPath: url.path) {
            let option: Data.WritingOptions = key == "loki.pendingIdeas" ? .completeFileProtectionUntilFirstUserAuthentication
                                                                          : .completeFileProtection
            guard (try? old.write(to: url, options: [.atomic, option])) != nil else { return }
        }
        d.removeObject(forKey: key)
    }
}
