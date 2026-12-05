import SwiftUI
import LocalAuthentication

/// Optional Face ID lock. Off until the member turns it on. When on, LOKI locks at launch
/// and whenever it leaves the screen, and opens with Face ID (or the iPhone passcode).
@MainActor
@Observable
final class AppLock {
    static let shared = AppLock()

    private static let enabledKey = "loki.faceIDLock"
    static let offeredKey = "loki.lockOffered"

    var isEnabled: Bool {
        didSet { UserDefaults.standard.set(isEnabled, forKey: Self.enabledKey) }
    }
    private(set) var isLocked: Bool
    private var checking = false

    private init() {
        let on = UserDefaults.standard.bool(forKey: Self.enabledKey)
        isEnabled = on
        isLocked = on
    }

    /// "Face ID", "Touch ID" or "Passcode", for labels.
    var methodName: String {
        let context = LAContext()
        _ = context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil)
        switch context.biometryType {
        case .faceID: return "Face ID"
        case .touchID: return "Touch ID"
        case .opticID: return "Optic ID"
        default: return "Passcode"
        }
    }

    /// True if this iPhone has Face ID or a passcode set up.
    var isAvailable: Bool {
        LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: nil)
    }

    func lockIfEnabled() {
        if isEnabled { isLocked = true }
    }

    /// Asks for Face ID, falling back to the iPhone passcode. Returns true on success.
    @discardableResult
    func unlock() async -> Bool {
        guard isLocked, !checking else { return !isLocked }
        checking = true
        defer { checking = false }
        if await Self.authenticate(reason: "Unlock LOKI") {
            isLocked = false
        }
        return !isLocked
    }

    /// Turning the lock on asks once, so nobody locks themselves out by mistake.
    func setEnabled(_ on: Bool) async -> Bool {
        if on {
            guard await Self.authenticate(reason: "Turn on the LOKI lock") else { return false }
        }
        isEnabled = on
        isLocked = false
        return true
    }

    func signedOut() {
        isEnabled = false
        isLocked = false
        UserDefaults.standard.removeObject(forKey: Self.offeredKey)
    }

    private static func authenticate(reason: String) async -> Bool {
        let context = LAContext()
        context.localizedCancelTitle = "Not now"
        do {
            return try await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)
        } catch {
            return false
        }
    }
}

/// Covers the app while it is locked.
struct LockScreen: View {
    let lock: AppLock

    var body: some View {
        ZStack {
            Color.lokiBackground.ignoresSafeArea()
            VStack(spacing: 18) {
                Text("LOKI").font(LokiFont.serif(34)).foregroundStyle(Color.lokiInk)
                Image(systemName: "lock.fill").font(.system(size: 28)).foregroundStyle(Color.lokiMuted)
                    .accessibilityHidden(true)
                Button {
                    Task { await lock.unlock() }
                } label: {
                    Label("Unlock with \(lock.methodName)", systemImage: lock.methodName == "Face ID" ? "faceid" : "lock.open")
                        .font(LokiFont.uiBold(16))
                        .frame(minWidth: 220, minHeight: 34)
                }
                .buttonStyle(.glassProminent)
            }
        }
        .task { await lock.unlock() }
    }
}

/// Shown once after the first sign-in: offer the Face ID lock and remind about the email.
struct WelcomeSafetySheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var turningOn = false
    let lock = AppLock.shared

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("Keep your account yours")
                    .font(LokiFont.serifBold(26)).foregroundStyle(Color.lokiInk)
                Card {
                    SectionLabel(text: "Your email")
                    Text(model.email ?? "")
                        .font(LokiFont.serif(16)).foregroundStyle(Color.lokiInk)
                    Text("This email is the only way into your account. Use one you'll keep for years, not a work or school address you might lose. You can change it anytime in Profile, Account.")
                        .font(LokiFont.ui(14)).foregroundStyle(Color.lokiMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if lock.isAvailable {
                    Card {
                        SectionLabel(text: "Lock LOKI with \(lock.methodName)")
                        Text("Your drafts, ideas and Theodore chats stay private even if someone else picks up your iPhone. You can turn this off anytime in Profile, Account.")
                            .font(LokiFont.ui(14)).foregroundStyle(Color.lokiMuted)
                            .fixedSize(horizontal: false, vertical: true)
                        PrimaryButton(title: "Turn on \(lock.methodName)", busy: turningOn) {
                            turningOn = true
                            Task {
                                if await lock.setEnabled(true) { finish() }
                                turningOn = false
                            }
                        }
                    }
                }
                Button("Not now") { finish() }
                    .font(LokiFont.uiBold(15))
                    .frame(maxWidth: .infinity)
            }
            .padding(24)
        }
        .background(Color.lokiBackground.ignoresSafeArea())
        .interactiveDismissDisabled()
    }

    private func finish() {
        UserDefaults.standard.set(true, forKey: AppLock.offeredKey)
        dismiss()
    }
}
