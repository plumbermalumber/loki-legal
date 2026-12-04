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

/// Which model Theodore thinks with. The member chooses in Settings, Theodore's brain.
enum Brain: String, CaseIterable, Identifiable {
    /// Apple's built-in model, on this iPhone. The default.
    case apple
    /// Apple's larger server model, on Private Cloud Compute. Needs internet; Apple keeps nothing.
    case cloud
    /// An open model LOKI downloads once, then runs on this iPhone.
    case local

    var id: String { rawValue }
}

/// Where the downloaded models' files live: Application Support (so iOS doesn't clear them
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

    private static func repoFolder(_ option: PrivateBrain.Option) -> URL {
        folder.appendingPathComponent("models--" + option.repo.replacingOccurrences(of: "/", with: "--"))
    }

    /// The folder holding the pinned version of a model's files.
    static func snapshot(_ option: PrivateBrain.Option) -> URL {
        repoFolder(option).appendingPathComponent("snapshots").appendingPathComponent(option.revision)
    }

    private static func verifiedKey(_ option: PrivateBrain.Option) -> String { "theodore.verified." + option.revision }

    /// True when the pinned version is on disk and its files matched LOKI's checksums.
    static func isReady(_ option: PrivateBrain.Option) -> Bool {
        UserDefaults.standard.bool(forKey: verifiedKey(option))
            && FileManager.default.fileExists(atPath: snapshot(option).appendingPathComponent("config.json").path)
    }

    /// True when some of the model's files are already on disk (so "Download" only needs to check them).
    static func hasFiles(_ option: PrivateBrain.Option) -> Bool {
        FileManager.default.fileExists(atPath: snapshot(option).appendingPathComponent("config.json").path)
    }

    /// Checks every downloaded file against the SHA-256 checksums built into LOKI, so a changed
    /// or tampered file is never used. Takes a few seconds; runs off the main thread.
    static func verify(_ option: PrivateBrain.Option) async -> Bool {
        let dir = snapshot(option)
        let ok = await Task.detached(priority: .userInitiated) { () -> Bool in
            let present = ((try? FileManager.default.contentsOfDirectory(atPath: dir.path)) ?? [])
                .filter { $0.hasSuffix(".json") || $0.hasSuffix(".safetensors") || $0.hasSuffix(".txt") || $0.hasSuffix(".jinja") }
            // Every model file must be one LOKI knows, and the essential ones must be there.
            let required = option.checksums.keys.filter { $0.hasSuffix(".json") || $0.hasSuffix(".safetensors") || $0.hasSuffix(".jinja") }
            guard required.allSatisfy(present.contains),
                  present.allSatisfy({ option.checksums[$0] != nil }) else { return false }
            for name in present {
                guard let digest = sha256(dir.appendingPathComponent(name)), digest == option.checksums[name] else { return false }
            }
            return true
        }.value
        UserDefaults.standard.set(ok, forKey: verifiedKey(option))
        return ok
    }

    private static func sha256(_ url: URL) -> String? {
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

    static func delete(_ option: PrivateBrain.Option) {
        try? FileManager.default.removeItem(at: repoFolder(option))
        UserDefaults.standard.removeObject(forKey: verifiedKey(option))
    }
}

/// Theodore's brain: Apple's on-device model, Apple's Private Cloud Compute, or an open model
/// downloaded once that then runs entirely on this iPhone.
@MainActor
@Observable
final class PrivateBrain {
    static let shared = PrivateBrain()

    struct Option: @unchecked Sendable, Identifiable {
        let id: String
        let name: String
        let maker: String
        let repo: String
        /// The exact version (Hugging Face commit) LOKI downloads. Never "main", so the files
        /// can't change underneath us.
        let revision: String
        /// SHA-256 of every file in that version, checked after downloading.
        let checksums: [String: String]
        let eos: String
        let gigabytes: Double
        let detail: String

        var configuration: ModelConfiguration {
            ModelConfiguration(id: repo, revision: revision, extraEOSTokens: [eos])
        }
    }

    enum State: Equatable {
        case notDownloaded
        case downloading(Double)
        case checking
        case ready
        case failed
        case tampered
        case noRoom
    }

    static let brainKey = "theodore.brain"
    static let localKey = "theodore.localModel"
    static let launchKey = "theodore.launching"
    nonisolated static let runningKey = "theodore.privateModelRunning"

    /// True once a downloaded model's weights are in memory in this session.
    nonisolated(unsafe) static var loaded = false

    /// Set while a downloaded model is answering. If LOKI closes unexpectedly mid-answer, the
    /// next launch sees it still set and switches Theodore back to Apple's model, so a crash
    /// can never leave the app stuck.
    nonisolated static func markRunning(_ on: Bool) {
        UserDefaults.standard.set(on, forKey: runningKey)
    }

    /// True when the last session ended unexpectedly while a downloaded model was answering.
    var recovered = false

    var brain: Brain = Brain(rawValue: UserDefaults.standard.string(forKey: PrivateBrain.brainKey) ?? "") ?? .apple {
        didSet {
            UserDefaults.standard.set(brain.rawValue, forKey: Self.brainKey)
            publish()
        }
    }

    /// Which downloaded model to use when the brain is `.local`.
    var chosen: String = UserDefaults.standard.string(forKey: PrivateBrain.localKey) ?? "" {
        didSet {
            UserDefaults.standard.set(chosen, forKey: Self.localKey)
            model = nil
            Self.loaded = false
            publish()
        }
    }

    var states: [String: State] = [:]
    var downloadingID: String?

    /// The downloaded model Theodore should use right now, or nil. Read from anywhere; only set
    /// on the main actor.
    nonisolated(unsafe) static var active: Any?
    nonisolated(unsafe) static var activeOption: Option?
    /// True when the member chose Private Cloud Compute.
    nonisolated(unsafe) static var cloudChosen = false

    // MARK: The downloadable models

    nonisolated private static let qwen3Shared: [String: String] = [
        "added_tokens.json": "c0284b582e14987fbd3d5a2cb2bd139084371ed9acbae488829a1c900833c680",
        "merges.txt": "8831e4f1a044471340f7c0a83d7bd71306a5b867e95fd870f74d0c5308a904d5",
        "special_tokens_map.json": "76862e765266b85aa9459767e33cbaf13970f327a0e88d1c65846c2ddd3a1ecd",
        "tokenizer.json": "aeb13307a71acd8fe81861d94ad54ab689df773318809eed3cbe794b4492dae4",
        "tokenizer_config.json": "253153d0738ceb4c668d2eff957714dd2bea0b56de772a9fdccd96cbf517e6a0",
        "vocab.json": "ca10d7e9fb3ed18575dd1e277a2579c16d108e32f27439684afa0e10b1440910",
    ]

    nonisolated private static let qwen35Shared: [String: String] = [
        "chat_template.jinja": "a4aee8afcf2e0711942cf848899be66016f8d14a889ff9ede07bca099c28f715",
        "preprocessor_config.json": "27225450ac9c6529872ee1924fcb0962ff5634834f817040f444118116f4e516",
        "processor_config.json": "14932921ca485d458a04dafd8069fbb0a4505622a48208d19ed247115801385b",
        "tokenizer.json": "87a7830d63fcf43bf241c3c5242e96e62dd3fdc29224ca26fed8ea333db72de4",
        "tokenizer_config.json": "e98f1901ac6f0adff67b1d540bfa0c36ac1a0cf59eb72ed78146ef89aafa1182",
        "video_preprocessor_config.json": "7768af27c1fafa9cc9011c1dc20067e03f8915e03b63504550e11d5066986d13",
        "vocab.json": "ce99b4cb2983d118806ce0a8b777a35b093e2000a503ebde25853284c9dfa003",
    ]

    nonisolated private static let gemma4Shared: [String: String] = [
        "chat_template.jinja": "2f1b4d75d067bae3fe44e676721c7f077d243bc007156cb9c2f8b5836613d082",
        "generation_config.json": "d4226bbe3117d2d253ba4609720ba82c6c4ce4627a9a6ae05387c78983ac03de",
        "processor_config.json": "de3e580aebdc98272d4c4547daffe6525fcbae18a83a0e0bcf0d7444d4ee6f37",
        "tokenizer.json": "cc8d3a0ce36466ccc1278bf987df5f71db1719b9ca6b4118264f45cb627bfe0f",
        "tokenizer_config.json": "080d9e1aff284e2f6043889cd05367966f7c7b80e025fbc0b06745e218158656",
    ]

    nonisolated private static func files(_ shared: [String: String], _ own: [String: String]) -> [String: String] {
        shared.merging(own) { _, mine in mine }
    }

    nonisolated static let qwen35_9B = Option(
        id: "qwen3.5-9b", name: "Qwen3.5 9B", maker: "Alibaba's Qwen team (China)",
        repo: "mlx-community/Qwen3.5-9B-4bit", revision: "8b2b98c00a6b4d291155e4890773ca8f769aee53",
        checksums: files(qwen35Shared, [
            "config.json": "a96942cb6a8a1d3f1d17514d81a1925d04362a6a3233b389d13012211baaa9f8",
            "model.safetensors.index.json": "dd023913fb87cfdae27fb11dcf695117c925833796ccac3c64117d6652d8ff1e",
            "model-00001-of-00002.safetensors": "a68b87558c6ef43f74c2bd63ce7e9092ceddc3101f3def0030774bae5f42aadd",
            "model-00002-of-00002.safetensors": "b0a770bf8469c7f3f18756a0e0283f1c1174344a83e059a4e483f6af4907352d",
        ]),
        eos: "<|im_end|>", gigabytes: 6.0,
        detail: "The strongest here. Newest Qwen (2026). Needs lots of free memory, so close other apps first.")

    nonisolated static let qwen35_4B = Option(
        id: "qwen3.5-4b", name: "Qwen3.5 4B", maker: "Alibaba's Qwen team (China)",
        repo: "mlx-community/Qwen3.5-4B-4bit", revision: "0e7ffd5c629ef7719d4cbc04069232580bfa9d9c",
        checksums: files(qwen35Shared, [
            "config.json": "f3efc81b2ea8d96a45301037d3ccccbcccdef44a961845c87f286aaddbc6eaaa",
            "model.safetensors.index.json": "52e534c41f7b97708329c85f762e5882bf48bd5955a422c6ae74eba321e6048a",
            "model.safetensors": "5fb9acd0246866381cf8c5c354c6db1019f6498eec4ccb4f5edcc71ffeacb2db",
        ]),
        eos: "<|im_end|>", gigabytes: 3.1,
        detail: "Newest Qwen (2026). Strong for its size, and faster than the 9B.")

    nonisolated static let gemma4_E4B = Option(
        id: "gemma4-e4b", name: "Gemma 4 E4B", maker: "Google (United States)",
        repo: "mlx-community/gemma-4-e4b-it-4bit", revision: "475b9088d29754a3379866cf5aeb6b41acd313c2",
        checksums: files(gemma4Shared, [
            "config.json": "780ccb3a514a5f1ced161d383f948fc22eca9b84b752ca19494f625bd9bad7a6",
            "model.safetensors.index.json": "f8accac59ee7efe87e0c298c854610b262c3cadd477407503147c71209ff0093",
            "model.safetensors": "932b8271fc3fe65adcc78b96c10c6268bbfb13e8f67d1358727c0d6ee97e1eff",
        ]),
        eos: "<turn|>", gigabytes: 5.2,
        detail: "Google's open model (2026). A choice for anyone who avoids models from China.")

    nonisolated static let gemma4_E2B = Option(
        id: "gemma4-e2b", name: "Gemma 4 E2B", maker: "Google (United States)",
        repo: "mlx-community/gemma-4-e2b-it-4bit", revision: "238767527555cb75a05732a84dff5d6ba0dd6809",
        checksums: files(gemma4Shared, [
            "config.json": "6397cb6eca41b911d1dcab74e17941351057bd759284052a2331918ff6f9246c",
            "model.safetensors.index.json": "edb157dbf495e23f37377af4a628a9ad13c4ee7937f93ccb36ec9e9a19940f16",
            "model.safetensors": "038e39a37a7667373d2c3991375446b10c96ae1d717a68674870343db376b76e",
        ]),
        eos: "<turn|>", gigabytes: 3.6,
        detail: "Google's smaller open model (2026). Not from China, and lighter on memory.")

    nonisolated static let qwen3_8B = Option(
        id: "qwen3-8b", name: "Qwen3 8B", maker: "Alibaba's Qwen team (China)",
        repo: "mlx-community/Qwen3-8B-4bit", revision: "545dc4251c05440727734bcd94334791f6ab0192",
        checksums: files(qwen3Shared, [
            "config.json": "e5485285fd7e289e76e9cffa112f6dc2e3426519082f7db9b69041589f81a218",
            "model.safetensors": "f2d29621aab300336ad645567ff38c42aac755513006ef4e8a579cf7ef5256d8",
            "model.safetensors.index.json": "3fb25463b4078b1fc27159daa605190029c2e965f533bf0b1b594f96cbfceb8a",
        ]),
        eos: "<|im_end|>", gigabytes: 4.6,
        detail: "The earlier Qwen (2025), the one LOKI offered first.")

    nonisolated static let qwen3_4B = Option(
        id: "qwen3-4b", name: "Qwen3 4B", maker: "Alibaba's Qwen team (China)",
        repo: "mlx-community/Qwen3-4B-4bit", revision: "4dcb3d101c2a062e5c1d4bb173588c54ea6c4d25",
        checksums: files(qwen3Shared, [
            "config.json": "b5efdcf3b0035a3638e7228dad4d85f5c4a23f156eb7cdb0b44c8366a5d34d9b",
            "model.safetensors": "e240c0bdc0ebb0681bf0da0f98d9719fd6ebe269a3633f81542c13e81345651d",
            "model.safetensors.index.json": "f7825defe5865d179c3b593173d37056be5f202dcb7153985cf74e75ecf1628b",
        ]),
        eos: "<|im_end|>", gigabytes: 2.3,
        detail: "The earlier Qwen (2025). The lightest choice.")

    /// The models this iPhone's memory can run, best first.
    /// (Option.all lists every model LOKI knows, for finishing downloads.)
    nonisolated static let options: [Option] = {
        let memory = Double(ProcessInfo.processInfo.physicalMemory) / 1_073_741_824
        if memory >= 10.5 { return [qwen35_9B, qwen35_4B, gemma4_E4B, gemma4_E2B, qwen3_8B] }
        if memory >= 7.2 { return [qwen35_4B, gemma4_E2B, qwen3_4B] }
        return []
    }()

    /// The downloaded model in use, if any (for labels and memory checks).
    nonisolated static var option: Option? { activeOption }

    /// Whether there's enough free memory right now to run a downloaded model safely.
    /// If not, Theodore uses Apple's on-device model for that request instead of risking a crash.
    nonisolated static var hasRoom: Bool {
        guard let o = activeOption else { return false }
        return hasRoom(for: o)
    }

    nonisolated static func hasRoom(for o: Option) -> Bool {
        let free = Double(os_proc_available_memory()) / 1_073_741_824
        if free == 0 { return true } // not reported (simulator)
        return free >= (loaded ? 0.8 : o.gigabytes + 1.0)
    }

    /// True when a downloaded model is chosen, ready and has room.
    nonisolated static var isOn: Bool { active != nil && hasRoom }

    /// True when Private Cloud Compute is chosen, allowed and available right now.
    /// Private mode always keeps Theodore on this iPhone.
    nonisolated static var cloudOn: Bool {
        guard cloudChosen, !PrivateMode.isOn else { return false }
        return cloudState() == .available
    }

    /// Private Cloud Compute's state, in LOKI's own words.
    enum CloudState { case available, notEligible, notReady, notApproved, needsUpdate }

    /// Asking the system is slow, and views read this often, so the answer is kept for 20 seconds.
    nonisolated(unsafe) private static var cachedCloud: (at: Date, value: CloudState)?
    nonisolated private static let cloudLock = NSLock()

    nonisolated static func cloudState() -> CloudState {
        cloudLock.lock(); defer { cloudLock.unlock() }
        if let c = cachedCloud, Date().timeIntervalSince(c.at) < 20 { return c.value }
        var v = CloudState.needsUpdate
        #if canImport(FoundationModels, _version: 2)
        if #available(iOS 27.0, *) {
            switch PrivateCloudComputeLanguageModel().availability {
            case .available: v = .available
            case .unavailable(.deviceNotEligible): v = .notEligible
            case .unavailable(.systemNotReady): v = .notReady
            case .unavailable: v = .notApproved
            }
        }
        #endif
        cachedCloud = (Date(), v)
        return v
    }

    /// Why Private Cloud Compute can't be used right now, in plain words, or nil if it can.
    static var cloudProblem: String? {
        if PrivateMode.isOn { return "Private mode is on, so Theodore stays on this iPhone." }
        switch cloudState() {
        case .available: return nil
        case .notEligible: return "This iPhone doesn't support Apple Intelligence, which Private Cloud Compute needs."
        case .notReady: return "Apple's servers aren't ready on this iPhone yet. Check that Apple Intelligence is on and you're online, then try again."
        case .notApproved: return "Private Cloud Compute isn't available to LOKI yet. Apple must approve LOKI for it first."
        case .needsUpdate: return "Needs iOS 27 or later."
        }
    }

    @ObservationIgnored private var model: Any?

    private init() {}

    /// Called at launch. Deliberately light: it only looks for files on disk and never opens
    /// the model library, so launching can't freeze. A model is set up the first time
    /// Theodore is asked something.
    func start() {
        let d = UserDefaults.standard
        // Carry over the choice from builds 10 to 15.
        if d.string(forKey: Self.brainKey) == nil, d.bool(forKey: "theodore.usePrivateModel.v2") {
            brain = .local
            chosen = Self.options.first { $0.name.hasPrefix("Qwen3 ") }?.id ?? ""
        }
        if d.bool(forKey: Self.runningKey) || d.bool(forKey: Self.launchKey) {
            // The last run ended unexpectedly: start on Apple's model to be safe.
            Self.markRunning(false)
            if brain == .local { recovered = true; brain = .apple }
        }
        d.set(true, forKey: Self.launchKey)
        for o in Self.options {
            states[o.id] = PrivateModelFiles.isReady(o) ? .ready : .notDownloaded
        }
        if !Self.options.contains(where: { $0.id == chosen }) {
            chosen = Self.options.first { states[$0.id] == .ready }?.id ?? ""
        }
        publish()
        // Pick up downloads that kept going while LOKI was closed.
        ModelDownloader.shared.restore { [weak self] ids in
            guard let self, let id = ids.first else { return }
            self.downloadingID = id
            if self.states[id] != .ready { self.states[id] = .downloading(0) }
        }
    }

    /// Called once LOKI has been running smoothly for a little while.
    func settled() {
        UserDefaults.standard.set(false, forKey: Self.launchKey)
    }

    static var supportsDownloads: Bool {
        #if canImport(FoundationModels, _version: 2)
        if #available(iOS 27.0, *) { return true }
        #endif
        return false
    }

    #if canImport(FoundationModels, _version: 2)
    /// The model, loaded from the files LOKI downloaded and checked. It never downloads anything
    /// itself, so it can only ever run the verified files.
    @available(iOS 27.0, *)
    private func makeModel(_ option: Option) -> MLXLanguageModel {
        if let m = model as? MLXLanguageModel, Self.activeOption?.id == option.id { return m }
        let folder = PrivateModelFiles.snapshot(option)
        return MLXLanguageModel(
            configuration: ModelConfiguration(directory: folder, extraEOSTokens: [option.eos]),
            weightsLocation: { _ in folder },
            load: { configuration, progress in
                try await loadModelContainer(
                    from: #hubDownloader(),
                    using: #huggingFaceTokenizerLoader(),
                    configuration: configuration,
                    progress: progress)
            })
    }
    #endif

    /// Downloads a model's files in the background (LOKI can be closed or the iPhone locked),
    /// checks them, then switches Theodore to it.
    func download(_ option: Option) {
        guard downloadingID == nil, Self.supportsDownloads else { return }
        // The files need their full size in free storage, plus a margin.
        let free = (try? URL(fileURLWithPath: NSHomeDirectory())
            .resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
            .volumeAvailableCapacityForImportantUsage) ?? 0
        if free > 0, Double(free) < (option.gigabytes + 1.0) * 1_000_000_000 {
            states[option.id] = .noRoom
            return
        }
        downloadingID = option.id
        states[option.id] = .downloading(0)
        ModelDownloader.shared.start(option)
    }

    func cancelDownload() {
        guard let id = downloadingID else { return }
        ModelDownloader.shared.cancel(id)
        states[id] = .notDownloaded
        downloadingID = nil
    }

    /// Progress from the background downloader.
    func downloadProgress(_ id: String, _ fraction: Double) {
        guard case .downloading = states[id] else { return }
        states[id] = .downloading(fraction)
    }

    /// Every file for a model has arrived (or one failed). Checks them before anything uses them.
    func filesArrived(_ id: String, ok: Bool) {
        // Can arrive after LOKI was relaunched in the background, so don't rely on earlier state.
        guard states[id] != .ready, states[id] != .checking,
              let option = Option.all.first(where: { $0.id == id }) else { return }
        downloadingID = nil
        guard ok else { states[id] = .failed; return }
        states[id] = .checking
        let foreground = UIApplication.shared.applicationState != .background
        Task {
            // Checking takes a few seconds; ask iOS for time in case LOKI is in the background.
            let token = UIApplication.shared.beginBackgroundTask(withName: "Check model")
            defer { if token != .invalid { UIApplication.shared.endBackgroundTask(token) } }
            guard await PrivateModelFiles.verify(option) else {
                // A file didn't match or is missing: throw it all away rather than use it.
                PrivateModelFiles.delete(option)
                states[id] = .tampered
                publish()
                return
            }
            states[id] = .ready
            if Self.options.contains(where: { $0.id == id }) {
                chosen = id
                brain = .local
            }
            publish()
            if !foreground { ModelDownloader.notifyReady(option.name) }
        }
    }

    /// Removes a model's files. If it was in use, Theodore goes back to Apple's model.
    func remove(_ option: Option) {
        if chosen == option.id {
            model = nil
            Self.loaded = false
            if brain == .local { brain = .apple }
            chosen = ""
        }
        PrivateModelFiles.delete(option)
        states[option.id] = .notDownloaded
        publish()
    }

    private func publish() {
        Self.cloudChosen = brain == .cloud
        #if canImport(FoundationModels, _version: 2)
        if #available(iOS 27.0, *), brain == .local,
           let option = Self.options.first(where: { $0.id == chosen }), states[option.id] == .ready {
            let m = makeModel(option)
            model = m
            Self.activeOption = option
            Self.active = m
            return
        }
        #endif
        Self.active = nil
        Self.activeOption = nil
    }
}

extension Theodore {
    /// A fresh session on whichever model is chosen. `onDevice` forces Apple's on-device model
    /// (used to retry when Private Cloud Compute fails, so Theodore keeps working offline).
    static func session(_ instructions: String, onDevice: Bool = false) -> LanguageModelSession {
        #if canImport(FoundationModels, _version: 2)
        if #available(iOS 27.0, *), !onDevice {
            if PrivateBrain.isOn, let m = PrivateBrain.active as? MLXLanguageModel {
                return LanguageModelSession(model: m, instructions: instructions)
            }
            if PrivateBrain.cloudOn {
                return LanguageModelSession(model: PrivateCloudComputeLanguageModel(), instructions: instructions)
            }
        }
        #endif
        // Otherwise always the on-device model, named explicitly: Private Cloud Compute is
        // only ever used when the member chose it above.
        return LanguageModelSession(model: SystemLanguageModel.default, instructions: instructions)
    }

    /// Which model is answering, in plain words, for labels.
    static var modelName: String {
        if PrivateBrain.isOn { return PrivateBrain.option?.name ?? "LOKI's downloaded model" }
        if PrivateBrain.cloudOn { return "Apple's Private Cloud Compute" }
        return "Apple's on-device model"
    }

    /// Where the answer is made, for labels.
    static var whereLabel: String {
        PrivateBrain.cloudOn && !PrivateBrain.isOn ? "on Apple's servers" : "on your iPhone"
    }
}

extension PrivateBrain.Option {
    /// Every model LOKI knows, whatever this iPhone can run.
    static var all: [PrivateBrain.Option] {
        [PrivateBrain.qwen35_9B, PrivateBrain.qwen35_4B, PrivateBrain.gemma4_E4B,
         PrivateBrain.gemma4_E2B, PrivateBrain.qwen3_8B, PrivateBrain.qwen3_4B]
    }
}
