import SwiftUI

/// Passwordless sign-in: enter an email, then tap the link we send to it on this iPhone.
struct SignInView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var openURL

    private enum Step { case email, sent }
    @State private var step: Step = .email
    @State private var email = ""
    @State private var busy = false
    @State private var error: String?
    @State private var resendIn = 0
    @FocusState private var focused: Bool

    private var emailLooksValid: Bool {
        let e = email.trimmingCharacters(in: .whitespaces)
        return e.contains("@") && e.contains(".") && e.count >= 5 && !e.contains(" ")
    }

    var body: some View {
        NavigationStack {
        ScrollView {
            VStack(spacing: 28) {
                Masthead()
                    .padding(.top, 48)

                Card {
                    if step == .email { emailStep } else { sentStep }
                    ErrorLine(text: error ?? model.linkError)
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
        .background(Color.lokiBackground.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .keyboardDoneButton()
        }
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
            PrimaryButton(title: "Email me a sign-in link", busy: busy, action: send)
                .disabled(!emailLooksValid)
        }
    }

    private var sentStep: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionLabel(text: "Check your email")
            Text("We sent a sign-in link to \(email).")
                .font(LokiFont.serif(17))
                .foregroundStyle(Color.lokiInk)
            Text("Open it in Mail on this iPhone and tap the link. LOKI will open and sign you in. The link works once and expires in an hour.")
                .font(LokiFont.serif(16))
                .foregroundStyle(Color.lokiInk)
                .fixedSize(horizontal: false, vertical: true)
            PrimaryButton(title: "Open Mail") {
                if let mail = URL(string: "message://") { openURL(mail) }
            }
            Text("Not there? Check junk mail. It comes from Supabase Auth.")
                .font(LokiFont.ui(13, relativeTo: .footnote))
                .foregroundStyle(Color.lokiMuted)
            HStack {
                Button("Use a different email") {
                    step = .email; error = nil; model.linkError = nil; focused = true
                }
                Spacer()
                Button(resendIn > 0 ? "New link in \(resendIn)s" : "Send a new link", action: send)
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
                try await model.sendLink(to: email)
                step = .sent
                resendIn = 60
                focused = false
            } catch {
                self.error = Friendly.message(error)
            }
        }
    }
}
