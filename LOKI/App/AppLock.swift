import SwiftUI
import UIKit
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
    /// Set when LOKI locks; the next time it's on screen, Face ID is asked for once, automatically.
    private var promptPending: Bool
    /// True while Face ID is on screen, so the app-switcher cover doesn't hide the app behind it.
    private(set) var checking = false

    private init() {
        let on = UserDefaults.standard.bool(forKey: Self.enabledKey)
        isEnabled = on
        isLocked = on
        promptPending = on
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
        if isEnabled { isLocked = true; promptPending = true }
    }

    /// Called when LOKI comes on screen. Asks for Face ID once; if that's cancelled,
    /// the Unlock button stays (asking again on every return would loop).
    func autoUnlock() async {
        guard isLocked, promptPending, UIApplication.shared.applicationState == .active else { return }
        promptPending = false
        await unlock()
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
            checking = true
            defer { checking = false }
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

/// Covers the app while it is locked. Looks like the end of the opening animation,
/// so launching or returning doesn't jump between two different logos.
struct LockScreen: View {
    let lock: AppLock

    var body: some View {
        ZStack {
            StillSplash()
            VStack {
                Spacer()
                Button {
                    Task { await lock.unlock() }
                } label: {
                    Label("Unlock with \(lock.methodName)", systemImage: lock.methodName == "Face ID" ? "faceid" : "lock.open")
                        .font(LokiFont.uiBold(16))
                        .frame(minWidth: 220, minHeight: 34)
                }
                .buttonStyle(.glass)
                .padding(.bottom, 60)
            }
        }
        .task { await lock.autoUnlock() }
    }
}

/// The opening screen's last frame, without animation.
struct StillSplash: View {
    var body: some View {
        ZStack {
            Color.lokiBackground.ignoresSafeArea()
            RadialGradient(colors: [Color.lokiBrass.opacity(0.14), .clear], center: .center, startRadius: 10, endRadius: 320)
                .ignoresSafeArea()
            VStack(spacing: 16) {
                HStack(spacing: 12) {
                    ForEach(Array("LOKI".enumerated()), id: \.offset) { _, letter in
                        Text(String(letter))
                            .font(LokiFont.display(68, relativeTo: .largeTitle))
                            .foregroundStyle(Color.lokiInk)
                    }
                }
                Rectangle().fill(Color.lokiBrass).frame(width: 140, height: 1.5)
                Text("Lawyering, Opinions, Knowledge, Insight")
                    .font(LokiFont.serifItalic(17, relativeTo: .headline))
                    .foregroundStyle(Color.lokiMuted)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("LOKI is locked")
    }
}

/// Shown once after the first sign-in: offer the Face ID lock and remind about the email.
struct WelcomeSafetySheet: View {
    /// Set once the member has read what LOKI is for.
    static let purposeKey = "loki.purposeSeen"
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var turningOn = false
    let lock = AppLock.shared

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("Welcome to LOKI")
                    .font(LokiFont.serifBold(28)).foregroundStyle(Color.lokiInk)
                Card {
                    SectionLabel(text: "What LOKI is for")
                    Text("LOKI is a public square for challenging the laws we live under. Lawmakers, attorneys, jailhouse lawyers and private citizens argue, vote and refine ideas together, to build something better.")
                        .font(LokiFont.serif(17)).foregroundStyle(Color.lokiInk)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("Everyone here is a Loki with a number, so ideas win on their merits. Disagree hard, stay civil, and nothing here is legal advice.")
                        .font(LokiFont.ui(14)).foregroundStyle(Color.lokiMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text("Keep your account yours")
                    .font(LokiFont.serifBold(22)).foregroundStyle(Color.lokiInk)
                    .padding(.top, 6)
                Card {
                    SectionLabel(text: "Your email")
                    Text(model.email ?? "")
                        .font(LokiFont.serif(16)).foregroundStyle(Color.lokiInk)
                    Text("This email is the only way into your account. Use one you'll keep for years, not a work or school address you might lose. You can change it anytime in Settings, Account.")
                        .font(LokiFont.ui(14)).foregroundStyle(Color.lokiMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if lock.isAvailable {
                    Card {
                        SectionLabel(text: "Lock LOKI with \(lock.methodName)")
                        Text("Your drafts, ideas and Theodore chats stay private even if someone else picks up your iPhone. You can turn this off anytime in Settings, Account.")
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
                Button(lock.isAvailable ? "Not now" : "Get started") { finish() }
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
        UserDefaults.standard.set(true, forKey: Self.purposeKey)
        dismiss()
    }
}
