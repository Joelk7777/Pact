import AuthenticationServices
import SwiftUI

struct AccountInput {
    static func acceptableName(_ name: String) -> Bool {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard (1...40).contains(trimmed.count) else { return false }
        return trimmed.unicodeScalars.allSatisfy { !CharacterSet.controlCharacters.contains($0) }
    }

    static func acceptableEmail(_ email: String) -> Bool {
        let value = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard (3...254).contains(value.count), !value.contains(" "), !value.contains("..") else { return false }
        let parts = value.split(separator: "@", omittingEmptySubsequences: false)
        guard parts.count == 2 else { return false }
        let host = parts[1]
        return !parts[0].isEmpty && host.contains(".") && !host.hasPrefix(".") && !host.hasSuffix(".")
    }

    static func acceptablePassword(_ password: String) -> Bool {
        (8...72).contains(password.count)
    }
}

/// Account entry points for onboarding.
struct AccountScreen: View {
    @Bindable var journey: Journey
    var logIn: Bool
    var back: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            OnboardingBar(back: back)
                .padding(.horizontal, 14)
                .allowsHitTesting(!journey.busy)
            ScrollView {
                AccountGate(journey: journey, logIn: logIn)
                    .padding(.horizontal, 24)
                    .padding(.top, 24)
                    .padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
        }
        .foregroundStyle(PactPalette.text)
        .tint(PactPalette.amber)
        .background(OnboardingScene())
    }
}

struct AccountGate: View {
    @Bindable var journey: Journey
    @State private var mode: Mode
    @State private var showSignedInActions: Bool
    @State private var name = ""
    @State private var email = ""
    @State private var password = ""
    @State private var confirm = ""
    @State private var fieldError: String?
    @FocusState private var focused: Field?

    private enum Mode { case join, enter, reset }
    private enum Field { case name, email, password, confirm }

    init(journey: Journey, logIn: Bool = false) {
        self.journey = journey
        _mode = State(initialValue: logIn ? .enter : .join)
        _showSignedInActions = State(initialValue: !logIn)
    }

    private var signedIn: Bool { showSignedInActions && journey.client?.auth.currentSession != nil }
    private var noteColor: Color { Color(red: 0.93, green: 0.55, blue: 0.52) }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(title).font(.system(size: 38, weight: .regular, design: .serif)).tracking(-1)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text(subtitle).font(.subheadline).foregroundStyle(PactPalette.muted)
                .fixedSize(horizontal: false, vertical: true)
            if journey.recovering {
                passwordFields(new: true)
                submit("Save password", updatePassword)
            } else if signedIn {
                signedInActions
            } else {
                switcher
                if mode == .join { credential(title: "Name", text: $name, field: .name, type: .name) }
                credential(title: "Email", text: $email, field: .email, type: .emailAddress, keyboard: .emailAddress)
                if mode != .reset { passwordFields(new: mode == .join) }
                submit(buttonTitle, submitForm)
                if mode == .enter {
                    Button("Forgot password") { switchMode(.reset) }
                        .font(.subheadline).frame(minHeight: 44).disabled(journey.busy)
                } else if mode == .reset {
                    Button("Back to log in") { switchMode(.enter) }
                        .font(.subheadline).frame(minHeight: 44).disabled(journey.busy)
                }
                if mode != .reset {
                    google
                    apple
                }
            }
            if let fieldError {
                Text(fieldError).font(.footnote).foregroundStyle(noteColor).fixedSize(horizontal: false, vertical: true)
            }
            if let feedback = journey.authFeedback {
                Text(feedback).font(.footnote).foregroundStyle(Ink.text).fixedSize(horizontal: false, vertical: true)
            }
        }
        .onAppear {
            if name.isEmpty { name = journey.draft.name }
        }
        .task { await journey.refreshAuthOptions() }
    }

    private var title: String {
        if journey.recovering { return "Choose a new password." }
        if signedIn { return journey.confirmed ? "Your Pact is ready." : "Save your Pact." }
        switch mode {
        case .join: return "Create your account."
        case .enter: return "Welcome back."
        case .reset: return "Reset your password."
        }
    }

    private var subtitle: String {
        if journey.recovering { return "This replaces the password for the account in the reset link." }
        if signedIn && journey.confirmed { return "Your saved commitment, streak, and settings are on this account." }
        if signedIn { return "This keeps the pact already on this iPhone. It doesn’t start onboarding over." }
        switch mode {
        case .join: return journey.confirmEmail ? "Save your pact to an account. We’ll email you a link to confirm it." : "Save your pact to an account."
        case .enter: return "Log in to the Pact you already keep."
        case .reset: return "We’ll email a link that opens Pact so you can choose a new password."
        }
    }

    private var buttonTitle: String {
        switch mode {
        case .join: "Create account"
        case .enter: "Log in"
        case .reset: "Send reset link"
        }
    }

    private var switcher: some View {
        HStack(spacing: 18) {
            modeButton("Sign Up", .join)
            modeButton("Log In", .enter)
            Spacer()
        }
    }

    private func modeButton(_ label: String, _ next: Mode) -> some View {
        Button { switchMode(next) } label: {
            Text(label).font(.subheadline.weight(.semibold))
                .foregroundStyle(mode == next ? PactPalette.ivory : PactPalette.muted)
                .padding(.bottom, 6)
                .overlay(alignment: .bottom) { Rectangle().fill(mode == next ? PactPalette.amber : .clear).frame(height: 1) }
                .frame(minHeight: 44)
        }
        .buttonStyle(.plain)
        .disabled(journey.busy)
    }

    private func switchMode(_ next: Mode) {
        mode = next
        fieldError = nil
        journey.authFeedback = nil
        password = ""
        confirm = ""
    }

    private func credential(title: String, text: Binding<String>, field: Field, type: UITextContentType, keyboard: UIKeyboardType = .default) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.caption.weight(.semibold)).foregroundStyle(.white.opacity(0.6))
            TextField(title, text: text)
                .textContentType(type)
                .keyboardType(keyboard)
                .textInputAutocapitalization(field == .name ? .words : .never)
                .autocorrectionDisabled()
                .focused($focused, equals: field)
                .padding(16)
                .background(PactPalette.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(PactPalette.border))
        }
    }

    private func passwordFields(new: Bool) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            secret("Password", text: $password, field: .password, type: new ? .newPassword : .password)
            if new { secret("Confirm password", text: $confirm, field: .confirm, type: .newPassword) }
        }
    }

    private func secret(_ title: String, text: Binding<String>, field: Field, type: UITextContentType) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.caption.weight(.semibold)).foregroundStyle(.white.opacity(0.6))
            SecureField(title, text: text)
                .textContentType(type)
                .focused($focused, equals: field)
                .padding(16)
                .background(PactPalette.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(PactPalette.border))
        }
    }

    private func submit(_ label: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(label).font(.headline)
                Spacer()
                if journey.busy { ProgressView().tint(.black) }
                else { Image(systemName: "arrow.right") }
            }
            .padding(.horizontal, 22).frame(minHeight: 56).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(PactPalette.background)
        .background(PactPalette.amber, in: Capsule())
        .disabled(journey.busy)
        .opacity(journey.busy ? 0.7 : 1)
    }

    private var signedInActions: some View {
        VStack(alignment: .leading, spacing: 12) {
            if journey.confirmed {
                submit("Open Pact") { journey.enter() }
            } else if journey.draft.sealed {
                submit("Save my Pact") { Task { await journey.saveCurrentPact() } }
            } else {
                submit("Make your Pact") {
                    if journey.draft.readyToSign {
                        journey.draft.moment = .bridge
                    } else {
                        journey.draft.inquiry = 0
                        journey.draft.moment = .interview
                    }
                }
            }
        }
    }

    private var google: some View {
        Button {
            let resumeOnboarding = mode == .join
            fieldError = nil
            focused = nil
            Task {
                if await journey.authenticateWithGoogle(resumeOnboarding: resumeOnboarding) {
                    showSignedInActions = true
                }
            }
        } label: {
            HStack(spacing: 12) {
                Image("GoogleMark")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 22, height: 22)
                    .accessibilityHidden(true)
                Text("Continue with Google")
                    .font(.body.weight(.medium))
            }
            .padding(.horizontal, 18)
            .frame(minHeight: 54)
            .foregroundStyle(Color(rgb: 0x1F1F1F))
            .background(.white, in: Capsule())
            .overlay(Capsule().strokeBorder(Color(rgb: 0x747775)))
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
        .disabled(journey.busy)
    }

    @ViewBuilder private var apple: some View {
        if journey.appleReady == true {
            SignInWithAppleButton(.continue, onRequest: journey.prepare) { result in
                let loggingIn = mode == .enter
                Task {
                    if await journey.authenticate(result, resumeOnboarding: !loggingIn) {
                        showSignedInActions = true
                    }
                }
            }
            .signInWithAppleButtonStyle(.white)
            .frame(height: 54)
            .clipShape(Capsule())
            .disabled(journey.busy)
        }
    }

    private func submitForm() {
        fieldError = nil
        focused = nil
        switch mode {
        case .join:
            guard AccountInput.acceptableName(name) else { fieldError = "Use a name of 1–40 characters, without line breaks."; return }
            guard AccountInput.acceptableEmail(email) else { fieldError = "Enter a valid email address."; return }
            guard AccountInput.acceptablePassword(password) else { fieldError = "Use at least 8 characters."; return }
            guard password == confirm else { fieldError = "Those passwords don’t match."; return }
            Task { await journey.createAccount(name: name, email: email, password: password) }
        case .enter:
            guard AccountInput.acceptableEmail(email) else { fieldError = "Enter a valid email address."; return }
            guard !password.isEmpty else { fieldError = "Enter your password."; return }
            Task {
                if await journey.logIn(email: email, password: password) {
                    showSignedInActions = true
                }
            }
        case .reset:
            guard AccountInput.acceptableEmail(email) else { fieldError = "Enter a valid email address."; return }
            Task { await journey.sendReset(email: email) }
        }
    }

    private func updatePassword() {
        fieldError = nil
        guard AccountInput.acceptablePassword(password) else { fieldError = "Use at least 8 characters."; return }
        guard password == confirm else { fieldError = "Those passwords don’t match."; return }
        Task { await journey.updatePassword(password) }
    }
}
