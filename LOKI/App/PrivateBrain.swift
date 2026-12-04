import Foundation
import Observation
import UIKit
import os
import CryptoKit
import FoundationModels
import MLXLMCommon
import MLXLLM
import MLXHuggingFace
import MLXFoundationModels
import HuggingFace
import Tokenizers

/// Where the private model's files live: Application Support (so iOS doesn't clear them
/// to free space), left out of iCloud backups (they can always be downloaded again).
enum PrivateModelFiles {
    static let folder: URL = {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("PrivateModel", isDirectory: true)
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        var url = base
        try? url.setResourceValues(values)
        return base
    }()

    /// Runs at launch, before anything opens the model library's download cache.
    static func configure() {
        setenv("HF_HUB_CACHE", folder.path, 1)
    }

    static var bytesOnDisk: Int64 {
        guard let files = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: [.totalFileAllocatedSizeKey]) else { return 0 }
        var total: Int64 = 0
        for case let url as URL in files {
            total += Int64((try? url.resourceValues(forKeys: [.totalFileAllocatedSizeKey]).totalFileAllocatedSize) ?? 0)
        }
        return total
    }

    /// The folder holding the pinned version of a model's files.
    static func snapshot(_ option: PrivateBrain.Option) -> URL {
        folder.appendingPathComponent("models--" + option.repo.replacingOccurrences(of: "/", with: "--"))
            .appendingPathComponent("snapshots").appendingPathComponent(option.revision)
    }

    private static func verifiedKey(_ option: PrivateBrain.Option) -> String { "theodore.verified." + option.revision }

    /// True when the pinned version is on disk and its files matched LOKI's checksums.
    static func isReady(_ option: PrivateBrain.Option) -> Bool {
        UserDefaults.standard.bool(forKey: verifiedKey(option))
            && FileManager.default.fileExists(atPath: snapshot(option).appendingPathComponent("model.safetensors").path)
    }

    /// Checks every downloaded file against the SHA-256 checksums built into LOKI, so a changed
    /// or tampered file is never used. Takes a few seconds; runs off the main thread.
    nonisolated static func verify(_ option: PrivateBrain.Option) async -> Bool {
        let dir = snapshot(option)
        let ok = await Task.detached(priority: .userInitiated) { () -> Bool in
            let present = ((try? FileManager.default.contentsOfDirectory(atPath: dir.path)) ?? [])
                .filter { $0.hasSuffix(".json") || $0.hasSuffix(".safetensors") || $0.hasSuffix(".txt") || $0.hasSuffix(".jinja") }
            // Every model file must be one LOKI knows, and the essential ones must be there.
            guard ["config.json", "model.safetensors", "tokenizer.json", "tokenizer_config.json"].allSatisfy(present.contains),
                  present.allSatisfy({ option.checksums[$0] != nil }) else { return false }
            for name in present {
                guard let digest = sha256(dir.appendingPathComponent(name)), digest == option.checksums[name] else { return false }
            }
            return true
        }.value
        UserDefaults.standard.set(ok, forKey: verifiedKey(option))
        return ok
    }

    nonisolated private static func sha256(_ url: URL) -> String? {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? handle.close() }
        var hasher = SHA256()
        while true {
            let chunk = autoreleasepool { try? handle.read(upToCount: 8 << 20) }
            guard let chunk, !chunk.isEmpty else { break }
            hasher.update(data: chunk)
        }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }

    static func deleteAll() {
        try? FileManager.default.removeItem(at: folder)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }
}

/// LOKI's private model: a larger open-source model (Qwen3, made by Alibaba's Qwen team and
/// released under the Apache 2.0 license) that is downloaded once and then runs entirely on
/// this iPhone. Drafts, chats and checks never leave the phone. Optional: Apple's built-in
/// model stays the default.
@MainActor
@Observable
final class PrivateBrain {
    static let shared = PrivateBrain()

    struct Option: @unchecked Sendable {
        let name: String
        let repo: String
        /// The exact version (Hugging Face commit) LOKI downloads. Never "main", so the files
        /// can't change underneath us.
        let revision: String
        /// SHA-256 of every file in that version, checked after downloading.
        let checksums: [String: String]
        let gigabytes: Double
        let comparison: String

        var configuration: ModelConfiguration {
            ModelConfiguration(id: repo, revision: revision, extraEOSTokens: ["<|im_end|>"])
        }
    }

    /// Files Qwen3 8B and 4B share.
    nonisolated private static let sharedChecksums: [String: String] = [
        "added_tokens.json": "c0284b582e14987fbd3d5a2cb2bd139084371ed9acbae488829a1c900833c680",
        "merges.txt": "8831e4f1a044471340f7c0a83d7bd71306a5b867e95fd870f74d0c5308a904d5",
        "special_tokens_map.json": "76862e765266b85aa9459767e33cbaf13970f327a0e88d1c65846c2ddd3a1ecd",
        "tokenizer.json": "aeb13307a71acd8fe81861d94ad54ab689df773318809eed3cbe794b4492dae4",
        "tokenizer_config.json": "253153d0738ceb4c668d2eff957714dd2bea0b56de772a9fdccd96cbf517e6a0",
        "vocab.json": "ca10d7e9fb3ed18575dd1e277a2579c16d108e32f27439684afa0e10b1440910",
    ]

    enum State: Equatable {
        case needsNewerSoftware
        case tooLittleMemory
        case notDownloaded
        case downloading(Double)
        case loading
        case checking
        case ready
        case failed
        case tampered
    }

    /// New key in build 12, so everyone starts on Apple's model after the launch freeze in build 11.
    static let useKey = "theodore.usePrivateModel.v2"
    static let launchKey = "theodore.launching"
    nonisolated static let runningKey = "theodore.privateModelRunning"

    /// True once the model's weights are in memory in this session.
    nonisolated(unsafe) static var loaded = false

    /// Set while the private model is answering. If LOKI closes unexpectedly mid-answer, the
    /// next launch sees it still set and switches Theodore back to Apple's model, so a crash
    /// can never leave the app stuck.
    nonisolated static func markRunning(_ on: Bool) {
        UserDefaults.standard.set(on, forKey: runningKey)
    }

    /// True when the last session ended unexpectedly while the private model was answering.
    var recovered = false

    /// Whether there's enough free memory right now to run the private model safely.
    /// If not, Theodore uses Apple's model for that request instead of risking a crash.
    nonisolated static var hasRoom: Bool {
        guard let o = option else { return false }
        let free = Double(os_proc_available_memory()) / 1_073_741_824
        if free == 0 { return true } // not reported (simulator)
        return free >= (loaded ? 0.8 : o.gigabytes + 1.0)
    }

    var state: State = .notDownloaded
    var useIt = UserDefaults.standard.bool(forKey: PrivateBrain.useKey) {
        didSet {
            UserDefaults.standard.set(useIt, forKey: Self.useKey)
            publish()
        }
    }

    /// The model Theodore should use right now, or nil for Apple's built-in model.
    /// Read from anywhere; only set on the main actor.
    nonisolated(unsafe) static var active: Any?

    /// The largest model this iPhone's memory can comfortably run.
    nonisolated static let option: Option? = {
        let memory = Double(ProcessInfo.processInfo.physicalMemory) / 1_073_741_824
        if memory >= 10.5 {
            return Option(name: "Qwen3 8B", repo: "mlx-community/Qwen3-8B-4bit",
                          revision: "545dc4251c05440727734bcd94334791f6ab0192",
                          checksums: sharedChecksums.merging([
                              "config.json": "e5485285fd7e289e76e9cffa112f6dc2e3426519082f7db9b69041589f81a218",
                              "model.safetensors": "f2d29621aab300336ad645567ff38c42aac755513006ef4e8a579cf7ef5256d8",
                              "model.safetensors.index.json": "3fb25463b4078b1fc27159daa605190029c2e965f533bf0b1b594f96cbfceb8a",
                          ]) { a, _ in a },
                          gigabytes: 4.6,
                          comparison: "about 2.5 times the size of Apple's built-in model")
        }
        if memory >= 7.2 {
            return Option(name: "Qwen3 4B", repo: "mlx-community/Qwen3-4B-4bit",
                          revision: "4dcb3d101c2a062e5c1d4bb173588c54ea6c4d25",
                          checksums: sharedChecksums.merging([
                              "config.json": "b5efdcf3b0035a3638e7228dad4d85f5c4a23f156eb7cdb0b44c8366a5d34d9b",
                              "model.safetensors": "e240c0bdc0ebb0681bf0da0f98d9719fd6ebe269a3633f81542c13e81345651d",
                              "model.safetensors.index.json": "f7825defe5865d179c3b593173d37056be5f202dcb7153985cf74e75ecf1628b",
                          ]) { a, _ in a },
                          gigabytes: 2.3,
                          comparison: "a little larger than Apple's built-in model; this iPhone doesn't have the memory for the 8B version")
        }
        return nil
    }()

    @ObservationIgnored private var model: Any?
    @ObservationIgnored private var downloadTask: Task<Void, Never>?

    private init() {}

    /// Called at launch. Deliberately light: it only looks for the model's files on disk and
    /// never opens the model library, so launching can't freeze. The model itself is set up the
    /// first time Theodore is asked something.
    func start() {
        let d = UserDefaults.standard
        if d.bool(forKey: Self.runningKey) || d.bool(forKey: Self.launchKey) {
            // The last run ended unexpectedly: start on Apple's model to be safe.
            Self.markRunning(false)
            if useIt { recovered = true }
            useIt = false
        }
        d.set(true, forKey: Self.launchKey)
        guard let option = Self.option else { state = .tooLittleMemory; return }
        #if canImport(FoundationModels, _version: 2)
        if #available(iOS 27.0, *) {
            state = PrivateModelFiles.isReady(option) ? .ready : .notDownloaded
            publish()
            return
        }
        #endif
        state = .needsNewerSoftware
    }

    /// Called once LOKI has been running smoothly for a little while.
    func settled() {
        UserDefaults.standard.set(false, forKey: Self.launchKey)
    }

    #if canImport(FoundationModels, _version: 2)
    @available(iOS 27.0, *)
    private func makeModel() -> MLXLanguageModel? {
        if let m = model as? MLXLanguageModel { return m }
        guard let option = Self.option else { return nil }
        let progress = LoadProgressHandlers(download: { p in
            let fraction = p.fractionCompleted
            Task { @MainActor in
                if case .downloading = PrivateBrain.shared.state {
                    PrivateBrain.shared.state = .downloading(fraction)
                }
            }
        })
        let m = #huggingFaceLanguageModel(configuration: option.configuration, progress: progress)
        model = m
        return m
    }
    #endif

    /// Downloads the model once (keep LOKI open), then loads it.
    func download() {
        guard downloadTask == nil else { return }
        #if canImport(FoundationModels, _version: 2)
        if #available(iOS 27.0, *), let m = makeModel() {
            state = .downloading(0)
            UIApplication.shared.isIdleTimerDisabled = true
            downloadTask = Task {
                defer {
                    UIApplication.shared.isIdleTimerDisabled = false
                    downloadTask = nil
                }
                do {
                    try await Task.detached(priority: .userInitiated) { try await m.preload() }.value
                    state = .checking
                    guard let option = Self.option, await PrivateModelFiles.verify(option) else {
                        // A file didn't match: throw it all away rather than use it.
                        model = nil
                        PrivateModelFiles.deleteAll()
                        state = .tampered
                        publish()
                        return
                    }
                    Self.loaded = true
                    state = .ready
                    useIt = true
                } catch {
                    state = .failed
                }
                publish()
            }
        }
        #endif
    }

    func cancelDownload() {
        downloadTask?.cancel()
        downloadTask = nil
        UIApplication.shared.isIdleTimerDisabled = false
        state = .notDownloaded
    }

    /// Removes the model files and goes back to Apple's built-in model.
    func remove() {
        useIt = false
        PrivateModelFiles.deleteAll()
        model = nil
        Self.loaded = false
        state = .notDownloaded
    }

    private func publish() {
        #if canImport(FoundationModels, _version: 2)
        if #available(iOS 27.0, *), useIt, state == .ready {
            Self.active = makeModel()
            return
        }
        #endif
        Self.active = nil
    }

    nonisolated static var isOn: Bool { active != nil && hasRoom }
}

extension Theodore {
    /// A fresh session on whichever model is chosen: LOKI's private model if it's
    /// downloaded and switched on, otherwise Apple's built-in model.
    static func session(_ instructions: String) -> LanguageModelSession {
        #if canImport(FoundationModels, _version: 2)
        if #available(iOS 27.0, *), PrivateBrain.isOn, let m = PrivateBrain.active as? MLXLanguageModel {
            return LanguageModelSession(model: m, instructions: instructions)
        }
        #endif
        // Always the on-device model, named explicitly: never Private Cloud Compute.
        return LanguageModelSession(model: SystemLanguageModel.default, instructions: instructions)
    }

    /// Which model is answering, in plain words, for labels.
    static var modelName: String {
        PrivateBrain.isOn ? (PrivateBrain.option?.name ?? "LOKI's private model") : "Apple's built-in model"
    }
}
