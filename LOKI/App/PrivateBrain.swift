import Foundation
import Observation
import UIKit
import os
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
        let configuration: ModelConfiguration
        let gigabytes: Double
        let comparison: String
    }

    enum State: Equatable {
        case needsNewerSoftware
        case tooLittleMemory
        case notDownloaded
        case downloading(Double)
        case loading
        case ready
        case failed
    }

    static let useKey = "theodore.usePrivateModel"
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
            return Option(name: "Qwen3 8B", configuration: LLMRegistry.qwen3_8b_4bit, gigabytes: 4.6,
                          comparison: "about 2.5 times the size of Apple's built-in model")
        }
        if memory >= 7.2 {
            return Option(name: "Qwen3 4B", configuration: LLMRegistry.qwen3_4b_4bit, gigabytes: 2.3,
                          comparison: "a little larger than Apple's built-in model; this iPhone doesn't have the memory for the 8B version")
        }
        return nil
    }()

    @ObservationIgnored private var model: Any?
    @ObservationIgnored private var downloadTask: Task<Void, Never>?

    private init() {}

    /// Called at launch: works out whether the model is already on this iPhone.
    func start() {
        if UserDefaults.standard.bool(forKey: Self.runningKey) {
            Self.markRunning(false)
            useIt = false
            recovered = true
        }
        guard let option = Self.option else { state = .tooLittleMemory; return }
        #if canImport(FoundationModels, _version: 2)
        if #available(iOS 27.0, *) {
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
            Task {
                switch await m.availability {
                case .available: state = .ready
                case .downloading: state = .downloading(0)
                case .unavailable(.deviceNotCapable): state = .tooLittleMemory
                case .unavailable(.downloadFailed): state = .failed
                default: state = .notDownloaded
                }
                publish()
            }
            return
        }
        #endif
        state = .needsNewerSoftware
    }

    /// Downloads the model once (keep LOKI open), then loads it.
    func download() {
        guard downloadTask == nil else { return }
        #if canImport(FoundationModels, _version: 2)
        if #available(iOS 27.0, *), let m = model as? MLXLanguageModel {
            state = .downloading(0)
            UIApplication.shared.isIdleTimerDisabled = true
            downloadTask = Task {
                defer {
                    UIApplication.shared.isIdleTimerDisabled = false
                    downloadTask = nil
                }
                do {
                    try await Task.detached(priority: .userInitiated) { try await m.preload() }.value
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
        start()
    }

    private func publish() {
        Self.active = (useIt && state == .ready) ? model : nil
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
        return LanguageModelSession(instructions: instructions)
    }

    /// Which model is answering, in plain words, for labels.
    static var modelName: String {
        PrivateBrain.isOn ? (PrivateBrain.option?.name ?? "LOKI's private model") : "Apple's built-in model"
    }
}
