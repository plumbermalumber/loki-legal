import SwiftUI

/// Passwordless sign-in: enter an email, then the code we send to it.
struct SignInView: View {
    @Environment(AppModel.self) private var model

    private enum Step { case email, code }
    @State private var step: Step = .email
    @State private var email = ""
    @State private var code = ""
    @State private var busy = false
    @State private var error: String?
    @State private var resendIn = 0
    @FocusState private var focused: Bool

    private var emailLooksValid: Bool {
        let e = email.trimmingCharacters(in: .whitespaces)
        return e.contains("@") && e.contains(".") && e.count >= 5 && !e.contains(" ")
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 28) {
                Masthead()
                    .padding(.top, 48)

                Card {
                    if step == .email { emailStep } else { codeStep }
                    ErrorLine(text: error)
                }

                VStack(spacing: 6) {
                    Text("No passwords. We use your email only to sign you in.")
                    Text("We never sell your data.")
                }
                .font(LokiFont.ui(13, relativeTo: .footnote))
                .foregroundStyle(Color.lokiMuted)
                .multilineTextAlignment(.center)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 32)
        }
        .scrollDismissesKeyboard(.interactively)
        .task(id: resendIn) {
            guard resendIn > 0 else { return }
            try? await Task.sleep(for: .seconds(1))
            resendIn -= 1
        }
    }

    // MARK: Steps

    private var emailStep: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionLabel(text: "Sign in or join")
            LokiField(label: "Email", text: $email, prompt: "you@example.com", focus: $focused)
                .textContentType(.emailAddress)
                .keyboardType(.emailAddress)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.send)
                .onSubmit(send)
            PrimaryButton(title: "Email me a code", busy: busy, action: send)
                .disabled(!emailLooksValid)
        }
    }

    private var codeStep: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionLabel(text: "Check your email")
            Text("We sent a code to \(email). It works once and expires in an hour.")
                .font(LokiFont.serif(16))
                .foregroundStyle(Color.lokiInk)
            LokiField(label: "Code", text: $code, prompt: "6-digit code", focus: $focused)
                .textContentType(.oneTimeCode)
                .keyboardType(.numberPad)
                .onChange(of: code) { _, new in
                    let digits = String(new.filter(\.isNumber).prefix(8))
                    if digits != new { code = digits }
                }
            PrimaryButton(title: "Sign in", busy: busy, action: verify)
                .disabled(code.count < 6)
            HStack {
                Button("Use a different email") {
                    step = .email; code = ""; error = nil; focused = true
                }
                Spacer()
                Button(resendIn > 0 ? "New code in \(resendIn)s" : "Send a new code", action: send)
                    .disabled(resendIn > 0 || busy)
            }
            .font(LokiFont.ui(14))
        }
    }

    // MARK: Actions

    private func send() {
        guard emailLooksValid, !busy else { return }
        email = email.trimmingCharacters(in: .whitespaces).lowercased()
        busy = true; error = nil
        Task {
            defer { busy = false }
            do {
                try await model.sendCode(to: email)
                step = .code
                code = ""
                resendIn = 60
                focused = true
            } catch {
                self.error = Friendly.message(error)
            }
        }
    }

    private func verify() {
        guard code.count >= 6, !busy else { return }
        busy = true; error = nil
        Task {
            defer { busy = false }
            do {
                try await model.verify(email: email, code: code)
            } catch {
                self.error = Friendly.message(error)
                code = ""
            }
        }
    }
}
