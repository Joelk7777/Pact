import AuthenticationServices
import SwiftUI

struct ProfilePage<Content: View>: View {
    let title: String
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) { content }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 32)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Ink.night.ignoresSafeArea())
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbarBackground(Ink.night, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
    }
}

struct ProfileAvatar: View {
    var size: CGFloat = 68

    var body: some View {
        ZStack {
            Circle().fill(Ink.raised)
            Image(systemName: "person.fill")
                .font(.system(size: size * 0.38, weight: .medium))
                .foregroundStyle(Ink.mint)
        }
        .frame(width: size, height: size)
        .accessibilityLabel("Profile picture placeholder")
    }
}

struct SettingsGroup<Content: View>: View {
    let title: String
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionCaption(text: title).padding(.leading, 4)
            VStack(spacing: 0) { content }
                .padding(.horizontal, 16)
                .background(Ink.surface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(.white.opacity(0.065)))
        }
    }
}

struct SettingsDivider: View {
    var body: some View {
        Rectangle().fill(.white.opacity(0.06)).frame(height: 1).padding(.leading, 40)
    }
}

struct SettingsLink<Destination: View>: View {
    let icon: String
    let title: String
    var detail: String?
    @ViewBuilder var destination: () -> Destination

    var body: some View {
        NavigationLink {
            destination()
        } label: {
            HStack(alignment: .center, spacing: 14) {
                Image(systemName: icon)
                    .font(.body.weight(.medium))
                    .foregroundStyle(Ink.mint)
                    .frame(width: 26)
                Text(title)
                    .font(.body)
                    .foregroundStyle(Ink.text)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                if let detail {
                    Text(detail)
                        .font(.subheadline)
                        .foregroundStyle(Ink.muted)
                        .lineLimit(1)
                }
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Ink.muted)
            }
            .padding(.vertical, 12)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

struct ProfileScreen: View {
    @Environment(Journey.self) private var journey
    @Environment(PracticeStore.self) private var store
    @Environment(ProfileStore.self) private var profile
    @Environment(Blocking.self) private var blocking
    @Environment(AppearanceSettings.self) private var appearance
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.dismiss) private var dismiss
    @State private var deleting = false

    var body: some View {
        ProfilePage(title: "Profile") {
            identity
            if profile.preview { previewPath }
            if store.error != nil {
                PracticeStatus()
            }
            if !profile.loaded, let error = profile.error {
                VStack(alignment: .leading, spacing: 6) {
                    Text(error).font(.footnote).foregroundStyle(Ink.muted)
                    Button("Retry") { Task { await profile.refresh() } }.font(.footnote)
                }
            }
            SettingsGroup(title: "Account") {
                SettingsLink(icon: "person", title: "Edit Profile") { EditProfileScreen() }
                SettingsDivider()
                SettingsLink(icon: "lock", title: "Privacy & Security") { PrivacyScreen() }
            }
            SettingsGroup(title: "Your Pact") {
                SettingsLink(icon: "signature", title: "My Commitments") { CommitmentsScreen() }
                SettingsDivider()
                SettingsLink(icon: "shield", title: "Blocking", detail: blockingDetail) { BlockingSettings() }
                SettingsDivider()
                SettingsLink(icon: "person.2", title: "Accountability Partner", detail: store.preview ? "Sign in" : (store.state?.partner ?? "None")) { PartnerScreen() }

            }
            SettingsGroup(title: "Preferences") {
                SettingsLink(icon: "bell", title: "Notifications", detail: profile.remindersActive ? "On" : "Off") { NotificationSettingsScreen() }
                SettingsDivider()
                SettingsLink(icon: "photo", title: "My Sanctuary", detail: appearance.theme.name) { SanctuarySettingsScreen() }
            }
            SettingsGroup(title: "Support") {
                SettingsLink(icon: "questionmark.circle", title: "Help & Support") { HelpScreen() }
                SettingsDivider()
                SettingsLink(icon: "doc.text", title: "Terms & Privacy") { TermsScreen() }
                SettingsDivider()
                SettingsLink(icon: "info.circle", title: "About Pact") { AboutScreen() }
            }
            accountActions
        }
        .refreshable {
            await profile.refresh()
            await store.refresh()
            blocking.refresh()
        }
        .task {
            await profile.refresh()
            blocking.refresh()
        }
        .onAppear { blocking.refresh() }
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } }
        }
        .sheet(isPresented: $deleting) { DeleteAccountSheet().environment(journey) }
        .alert("Pact", isPresented: Binding(
            get: { journey.message != nil && !deleting },
            set: { if !$0 { journey.message = nil } }
        )) {
            Button("OK", role: .cancel) { journey.message = nil }
        } message: {
            Text(journey.message ?? "")
        }
    }

    private var identity: some View {
        HStack(alignment: .center, spacing: 16) {
            ProfileAvatar()
            VStack(alignment: .leading, spacing: 6) {
                if profile.preview { SectionCaption(text: "Preview account") }
                Text(profile.loaded || profile.preview ? profile.resolvedName : "Loading profile")
                    .font(.title3.weight(.semibold))
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                if profile.preview {
                    EmptyView()
                } else if let email = profile.email {
                    Text(email)
                        .font(.subheadline)
                        .foregroundStyle(Ink.muted)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                } else if profile.loaded {
                    Text("Signed in with Apple")
                        .font(.subheadline)
                        .foregroundStyle(Ink.muted)
                }

            }
            Spacer(minLength: 0)
        }
    }

    private var previewPath: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button { journey.endPreview() } label: {
                Text("Sign up or sign in")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .foregroundStyle(Ink.night)
                    .background(Ink.mint, in: Capsule())
            }
            .buttonStyle(.plain)
            .disabled(journey.busy)

        }
    }

    private var blockingDetail: String {
        if !blocking.supported { return "Unavailable" }
        return blocking.enforcing ? "On" : "Off"
    }

    private var accountActions: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionCaption(text: "Account actions").padding(.leading, 4)
            VStack(spacing: 0) {
                Button { Task { await journey.leave() } } label: {
                    Text(journey.preview ? "Leave preview" : "Sign Out")
                        .font(.body)
                        .foregroundStyle(Ink.text)
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.plain)
                .disabled(journey.busy)
                if journey.confirmed {
                    SettingsDivider().padding(.leading, 0)
                    Button { deleting = true } label: {
                        Text("Delete Account")
                            .font(.body)
                            .foregroundStyle(Color(red: 0.93, green: 0.55, blue: 0.52))
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.plain)
                    .disabled(journey.busy)
                }
            }
            .padding(.horizontal, 16)
            .background(Ink.surface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(.white.opacity(0.065)))
            if journey.busy { ProgressView().frame(maxWidth: .infinity) }
        }
    }
}

private struct DeleteAccountSheet: View {
    @Environment(Journey.self) private var journey
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("Delete your Pact account?")
                    .font(.title2.weight(.semibold))
                    .fixedSize(horizontal: false, vertical: true)
                Text("This is permanent. Pact deletes your profile, motivation, commitment, signature, tracking history, and messages, including groups you own. Previously reported messages may remain as moderation evidence. Confirm with Apple to delete the account.")
                    .foregroundStyle(Ink.muted)
                    .fixedSize(horizontal: false, vertical: true)
                if journey.busy { ProgressView("Deleting account") }
                SignInWithAppleButton(.continue, onRequest: { _ in }) { result in
                    Task { await journey.deleteAccount(result) }
                }
                .signInWithAppleButtonStyle(.white)
                .frame(height: 52)
                .clipShape(Capsule())
                .disabled(journey.busy)
                .accessibilityLabel("Confirm deletion with Apple")
                if let message = journey.message {
                    Text(message).font(.footnote).foregroundStyle(Ink.muted)
                }
                Button("Cancel") {
                    journey.message = nil
                    dismiss()
                }
                .frame(minHeight: 44)
                .disabled(journey.busy)
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Ink.night.ignoresSafeArea())
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(Ink.night)
        .interactiveDismissDisabled(journey.busy)
    }
}
