import SwiftUI
import PencilKit
import AuthenticationServices
import CryptoKit
import Supabase

enum Moment: Int, Codable, CaseIterable {
    /// Welcome → questions → bridge → signature → tour slides → account.
    case welcome = 0, interview = 11, bridge = 12, commitment = 2, tour = 13, account = 7, beginning = 14, connection = 15, personalize = 16, startJourney = 17

    /// Drafts saved on retired screens resume on the closest step in the current flow.
    init(stored: Int) {
        switch stored {
        case Moment.welcome.rawValue: self = .welcome
        case Moment.interview.rawValue: self = .interview
        case Moment.bridge.rawValue, 3: self = .bridge
        case Moment.commitment.rawValue, 1: self = .commitment
        case Moment.tour.rawValue: self = .tour
        case Moment.account.rawValue, 4, 5, 6, 8, 9, 10: self = .account
        case 14: self = .beginning
        case 15: self = .connection
        case 16: self = .personalize
        case 17: self = .startJourney
        default: self = .welcome
        }
    }
}

struct JourneyDraft: Codable {
    var moment = Moment.welcome
    var ink = Data()
    var inkWidth: Double = 0
    var inkHeight: Double = 0
    var intention = ""
    var sealed = false
    var sealedOn: Date?
    var goal = "abstinence"
    var start = Date.now
    var target = 4
    var zone = TimeZone.current.identifier
    var owner: UUID?
    var name = ""
    var sanctuary = SanctuaryID.threshold
    /// Index into the current question list. Sensitive answers stay codes, not a written history.
    var inquiry = 0
    var arrival = ""
    var ageBand = ""
    var guardianAck = false
    var struggle = ""
    var lastEpisode = ""
    var usesSuggestedSupportTimes = false
    var supportReminderMinutes: [Int] = []
    var loopiColor = "Ivory"
    var loopiNickname = ""
    private var questionVersion = 2
    var urgeTimes: [String] = []
    var triggers: [String] = []
    var aim = ""

    var younger: Bool { ageBand == "13_15" || ageBand == "16_17" }
    /// Explicit wording only after an adult age range. Skipped or younger answers stay general.
    var explicitTerms: Bool { ["18_24", "25_34", "35_plus"].contains(ageBand) }
    var readyToSign: Bool {
        !arrival.isEmpty && !aim.isEmpty && ageBand != "under13" && !ageBand.isEmpty && (!younger || guardianAck)
    }
    /// What the first saved goal should be. The server applies the same rule.
    var practiceGoal: String { (aim == "fewer" || aim == "steadier") ? "reduction" : "abstinence" }
    var practiceTarget: Int {
        switch aim {
        case "fewer": 3
        case "steadier": 5
        case "clearer": 4
        case "stop": 7
        default: target
        }
    }

    private enum CodingKeys: String, CodingKey {
        case moment, ink, inkWidth, inkHeight, intention, sealed, sealedOn, goal, start, target, zone, owner, name, sanctuary
        case supportReminderMinutes, usesSuggestedSupportTimes, loopiColor, loopiNickname, questionVersion
        case inquiry, arrival, ageBand, guardianAck, struggle, lastEpisode, urgeTimes, triggers, aim
    }

    init(moment: Moment = .welcome, ink: Data = Data(), goal: String = "abstinence", start: Date = .now, target: Int = 4, zone: String = TimeZone.current.identifier, owner: UUID? = nil, name: String = "") {
        self.moment = moment
        self.ink = ink
        self.goal = goal
        self.start = start
        self.target = target
        self.zone = zone
        self.owner = owner
        self.name = name
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        moment = Moment(stored: try values.decodeIfPresent(Int.self, forKey: .moment) ?? 0)
        ink = try values.decodeIfPresent(Data.self, forKey: .ink) ?? Data()
        inkWidth = try values.decodeIfPresent(Double.self, forKey: .inkWidth) ?? 0
        inkHeight = try values.decodeIfPresent(Double.self, forKey: .inkHeight) ?? 0
        intention = try values.decodeIfPresent(String.self, forKey: .intention) ?? ""
        sealed = try values.decodeIfPresent(Bool.self, forKey: .sealed) ?? false
        sealedOn = try values.decodeIfPresent(Date.self, forKey: .sealedOn)
        goal = try values.decodeIfPresent(String.self, forKey: .goal) ?? "abstinence"
        start = try values.decodeIfPresent(Date.self, forKey: .start) ?? .now
        target = try values.decodeIfPresent(Int.self, forKey: .target) ?? 4
        zone = try values.decodeIfPresent(String.self, forKey: .zone) ?? TimeZone.current.identifier
        owner = try values.decodeIfPresent(UUID.self, forKey: .owner)
        name = try values.decodeIfPresent(String.self, forKey: .name) ?? ""
        sanctuary = SanctuaryID(stored: try values.decodeIfPresent(String.self, forKey: .sanctuary))
        inquiry = try values.decodeIfPresent(Int.self, forKey: .inquiry) ?? 0
        arrival = try values.decodeIfPresent(String.self, forKey: .arrival) ?? ""
        ageBand = try values.decodeIfPresent(String.self, forKey: .ageBand) ?? ""
        guardianAck = try values.decodeIfPresent(Bool.self, forKey: .guardianAck) ?? false
        struggle = try values.decodeIfPresent(String.self, forKey: .struggle) ?? ""
        lastEpisode = try values.decodeIfPresent(String.self, forKey: .lastEpisode) ?? ""
        usesSuggestedSupportTimes = try values.decodeIfPresent(Bool.self, forKey: .usesSuggestedSupportTimes) ?? false
        supportReminderMinutes = try values.decodeIfPresent([Int].self, forKey: .supportReminderMinutes) ?? []
        urgeTimes = try values.decodeIfPresent([String].self, forKey: .urgeTimes) ?? []
        triggers = try values.decodeIfPresent([String].self, forKey: .triggers) ?? []
        aim = try values.decodeIfPresent(String.self, forKey: .aim) ?? ""
        loopiColor = try values.decodeIfPresent(String.self, forKey: .loopiColor) ?? "Ivory"
        loopiNickname = try values.decodeIfPresent(String.self, forKey: .loopiNickname) ?? ""
        if try values.decodeIfPresent(Int.self, forKey: .questionVersion) == nil, moment == .interview {
            if inquiry == 0 { inquiry = ageBand.isEmpty ? 0 : (younger ? 2 : 1) }
            else if inquiry == 1 { inquiry = 0 }
            else if inquiry == 2 && younger { inquiry = 1 }
        }

    }

    func encode(to encoder: Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(moment, forKey: .moment)
        try values.encode(ink, forKey: .ink)
        try values.encode(inkWidth, forKey: .inkWidth)
        try values.encode(inkHeight, forKey: .inkHeight)
        try values.encode(intention, forKey: .intention)
        try values.encode(sealed, forKey: .sealed)
        try values.encodeIfPresent(sealedOn, forKey: .sealedOn)
        try values.encode(goal, forKey: .goal)
        try values.encode(start, forKey: .start)
        try values.encode(target, forKey: .target)
        try values.encode(zone, forKey: .zone)
        try values.encodeIfPresent(owner, forKey: .owner)
        try values.encode(name, forKey: .name)
        try values.encode(sanctuary.rawValue, forKey: .sanctuary)
        try values.encode(inquiry, forKey: .inquiry)
        try values.encode(arrival, forKey: .arrival)
        try values.encode(ageBand, forKey: .ageBand)
        try values.encode(guardianAck, forKey: .guardianAck)
        try values.encode(struggle, forKey: .struggle)
        try values.encode(lastEpisode, forKey: .lastEpisode)
        try values.encode(usesSuggestedSupportTimes, forKey: .usesSuggestedSupportTimes)
        try values.encode(supportReminderMinutes, forKey: .supportReminderMinutes)
        try values.encode(urgeTimes, forKey: .urgeTimes)
        try values.encode(triggers, forKey: .triggers)
        try values.encode(aim, forKey: .aim)
        try values.encode(loopiColor, forKey: .loopiColor)
        try values.encode(loopiNickname, forKey: .loopiNickname)
        try values.encode(questionVersion, forKey: .questionVersion)
    }
}

@MainActor @Observable
final class Journey {
    private static let file = URL.applicationSupportDirectory.appending(path: "journey.json")
    let client = BackendConfiguration().map { SupabaseClient(supabaseURL: $0.url, supabaseKey: $0.publishableKey) }
    private var persistDraft = true
    var draft: JourneyDraft {
        didSet { guard persistDraft else { return }
            do {
                try FileManager.default.createDirectory(at: Self.file.deletingLastPathComponent(), withIntermediateDirectories: true)
                try JSONEncoder().encode(draft).write(to: Self.file, options: [.atomic, .completeFileProtection])
            } catch { message = "Your progress could not be saved on this device." }
        }
    }
    func signature() async throws -> Data? {
        guard confirmed, let client else { return nil }
        struct Record: Decodable { let signature_path: String? }
        let record: Record = try await client.from("commitments").select("signature_path").single().execute().value
        guard let path = record.signature_path else { return nil }
        return try await client.storage.from("signatures").download(path: path)
    }

    func deleteAccount(_ result: Result<ASAuthorization, Error>) async {
        guard confirmed, let client, !busy else { return }
        busy = true
        defer { busy = false }
        do {
            let authorization = try result.get()
            guard let credential = authorization.credential as? ASAuthorizationAppleIDCredential,
                  let data = credential.authorizationCode, let code = String(data: data, encoding: .utf8),
                  let id = client.auth.currentUser?.id else { throw CocoaError(.userCancelled) }
            try await client.functions.invoke("delete-account", options: .init(body:["code":code]))
            try TaskClips.clear(id.uuidString)
            PactReminders.clear()
            try? await client.auth.signOut(scope:.local)
            let files = try FileManager.default.contentsOfDirectory(at: URL.applicationSupportDirectory, includingPropertiesForKeys:nil)
            for file in files where file.lastPathComponent.hasPrefix("practice-" + id.uuidString + "-") {
                try FileManager.default.removeItem(at:file)
            }
            confirmed = false
            preview = false
            draft = JourneyDraft()
            setHome(false)
            AppearanceSettings.live.sanctuary = .threshold
        } catch {
            if (error as NSError).code != ASAuthorizationError.canceled.rawValue {
                message = "Deletion couldn’t be confirmed. Check the connection and Apple authorization, then retry."
            }
        }
    }

    var recordingOwner: String? { preview ? "preview" : client?.auth.currentUser?.id.uuidString }

    func leave() async {
        do {
            if preview {
                try TaskClips.clear("preview")
                try? FileManager.default.removeItem(at: PracticeStore.previewFile)
                try? FileManager.default.removeItem(at: ProfileStore.previewFile)
            }
            if confirmed { try await client?.auth.signOut() }
            PactReminders.clear()
            confirmed = false
            preview = false
            draft = JourneyDraft()
            setHome(false)
            AppearanceSettings.live.sanctuary = .threshold
        } catch {
            // The SDK clears its local session before attempting remote revocation.
            if client?.auth.currentSession == nil {
                PactReminders.clear()
                confirmed = false
                preview = false
                draft = JourneyDraft()
                setHome(false)
                AppearanceSettings.live.sanctuary = .threshold
                message = "Signed out on this iPhone. Remote session revocation could not be confirmed."
            } else { message = "Couldn’t sign out. Please try again." }
        }
    }
    var message: String?
    var authFeedback: String?
    var busy = false
    var home = false
    var restoring = true
    var confirmed = false
    var preview = false
    var recovering = false
    var confirmEmail = true
    var appleReady: Bool?
    var googleReady: Bool?
    private var nonce = ""
    private var authWatch: Task<Void, Never>?
    static let authRedirect = URL(string: "pact://auth")

    init() {
        draft = (try? JSONDecoder().decode(JourneyDraft.self, from: Data(contentsOf: Self.file))) ?? JourneyDraft()
        startAuthWatch()
    }

    func startAuthWatch() {
        guard authWatch == nil, let client else { return }
        authWatch = Task {
            for await change in client.auth.authStateChanges {
                guard change.event == .passwordRecovery else { continue }
                recovering = true
                preview = false
                setHome(false)
                draft.moment = .account
            }
        }
    }

    func open(_ url: URL) {
        client?.auth.handle(url)
    }

    func refreshAuthOptions() async {
        guard let config = BackendConfiguration(),
              var parts = URLComponents(url: config.url, resolvingAgainstBaseURL: false) else {
            appleReady = false
            return
        }
        parts.path = "/auth/v1/settings"
        guard let endpoint = parts.url else { appleReady = false; return }
        var request = URLRequest(url: endpoint)
        request.setValue(config.publishableKey, forHTTPHeaderField: "apikey")
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else { appleReady = false; return }
            let settings = try JSONDecoder().decode(AuthProjectSettings.self, from: data)
            appleReady = settings.external.apple
            googleReady = settings.external.google
            confirmEmail = settings.mailer_autoconfirm != true
        } catch {
            appleReady = false
        }
    }

    func endPreview() {
        try? TaskClips.clear("preview")
        try? FileManager.default.removeItem(at: PracticeStore.previewFile)
        try? FileManager.default.removeItem(at: ProfileStore.previewFile)
        PactReminders.clear()
        preview = false
        confirmed = false
        setHome(false)
        draft.moment = .account
    }

    func createAccount(name: String, email: String, password: String) async {
        guard !busy else { return }
        guard let client else { authFeedback = "Pact isn’t connected to an account service yet."; return }
        draft.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let address = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        busy = true
        authFeedback = nil
        defer { busy = false }
        do {
            let response = try await client.auth.signUp(email: address, password: password, data: ["display_name": .string(draft.name)], redirectTo: Self.authRedirect)
            if let session = response.session {
                try await continueAfterSession(session, client)
            } else {
                authFeedback = confirmEmail
                    ? "Confirm \(address), then log in. Your pact stays on this iPhone until then."
                    : "Your account was created. Log in to continue."
            }
        } catch {
            authFeedback = Self.authMessage(error)
        }
    }

    func logIn(email: String, password: String) async -> Bool {
        guard !busy else { return false }
        guard let client else { authFeedback = "Pact isn’t connected to an account service yet."; return false }
        let address = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        busy = true
        authFeedback = nil
        defer { busy = false }
        do {
            let session = try await client.auth.signIn(email: address, password: password)
            try await continueAfterSession(session, client, resumeOnboarding: false)
            return authFeedback == nil
        } catch {
            authFeedback = Self.authMessage(error)
            return false
        }
    }

    func sendReset(email: String) async {
        guard !busy else { return }
        guard let client else { authFeedback = "Pact isn’t connected to an account service yet."; return }
        let address = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        busy = true
        authFeedback = nil
        defer { busy = false }
        do {
            try await client.auth.resetPasswordForEmail(address, redirectTo: Self.authRedirect)
            authFeedback = "If an account exists for \(address), a reset link is on its way. Open it on this iPhone. Supabase Auth must allow the redirect pact://auth."
        } catch {
            authFeedback = Self.authMessage(error)
        }
    }

    func updatePassword(_ password: String) async {
        guard !busy else { return }
        guard let client, client.auth.currentSession != nil else {
            authFeedback = "Open the reset link again. This reset session has ended."
            return
        }
        busy = true
        authFeedback = nil
        defer { busy = false }
        do {
            _ = try await client.auth.update(user: UserAttributes(password: password))
            recovering = false
            let session = try await client.auth.session
            try await continueAfterSession(session, client)
        } catch {
            authFeedback = Self.authMessage(error)
        }
    }

    func saveCurrentPact() async {
        guard !busy else { return }
        guard let client, let id = client.auth.currentUser?.id, client.auth.currentSession != nil else {
            authFeedback = "Sign in before saving your Pact."
            return
        }
        guard draft.sealed else { draft.moment = .commitment; return }
        busy = true
        authFeedback = nil
        defer { busy = false }
        do {
            try await load(id, client)
            if !confirmed && !home { draft.moment = .commitment }
        } catch {
            authFeedback = Self.authMessage(error)
        }
    }

    func restore() async {
        defer { restoring = false }
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-previewSanctuary") {
            preview = true
            setHome(true)
            AppearanceSettings.live.sanctuary = draft.sanctuary
            return
        }
        if ProcessInfo.processInfo.arguments.contains("-showAccount") {
            persistDraft = false
            preview = false
            setHome(false)
            draft.moment = .account
            return
        }
        if let moment = Self.debugMoment {
            persistDraft = false
            preview = false
            setHome(false)
            draft.moment = moment
            draft.sanctuary = AppearanceSettings.live.sanctuary
            return
        }
        #if targetEnvironment(simulator)
        if client?.auth.currentSession == nil, UserDefaults.standard.bool(forKey: "ReplayOnboardingForRecording") {
            persistDraft = false
            draft = JourneyDraft()
            return
        }
        #endif
        #endif
        guard let client, client.auth.currentSession != nil else {
            AppearanceSettings.live.sanctuary = draft.sanctuary
            return
        }
        do {
            let user = try await client.auth.session.user.id
            try await load(user, client)
            if recovering {
                setHome(false)
                draft.moment = .account
            }
        } catch { draft.moment = .account; message = "Reconnect to restore your Pact." }
    }

    private func load(_ id: UUID, _ client: SupabaseClient) async throws {
        struct Record: Decodable { let id: UUID }
        let rows: [Record] = try await client.from("commitments").select("id").eq("id", value: id).execute().value
        if !rows.isEmpty {
            await applyName(id, client)
            if let theme = await storedSanctuary(id, client) {
                AppearanceSettings.live.sanctuary = theme
            }
            confirmed = true
            if recovering {
                setHome(false)
                draft.moment = .account
            } else if draft.owner == id && draft.sealed && draft.moment == .account {
                // Recover local choices if the server saved the Pact before the app closed.
                enter()
            } else {
                setHome(true)
                draft = JourneyDraft()
            }
            return
        }
        if draft.owner != nil && draft.owner != id { draft = JourneyDraft() }
        draft.owner = id
        AppearanceSettings.live.sanctuary = draft.sanctuary
        if draft.sealed && draft.moment == .account { try await finish(id, client) }
    }

    private func continueAfterSession(_ session: Session, _ client: SupabaseClient, resumeOnboarding: Bool = true) async throws {
        guard client.auth.currentSession?.user.id == session.user.id else {
            authFeedback = "Pact didn’t receive a confirmed session."
            return
        }
        try await load(session.user.id, client)
        if recovering {
            setHome(false)
            draft.moment = .account
        } else if !confirmed && !home {
            if !resumeOnboarding || draft.sealed {
                draft.moment = .account
            } else if draft.readyToSign {
                draft.moment = .commitment
            } else {
                draft.moment = .interview
            }
        }
    }

    private func applyName(_ id: UUID, _ client: SupabaseClient) async {
        let name = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard AccountInput.acceptableName(name) else { return }
        struct Row: Decodable { let display_name: String }
        struct Patch: Encodable { let display_name: String }
        do {
            let row: Row = try await client.from("profiles").select("display_name").eq("id", value: id).single().execute().value
            guard row.display_name.isEmpty else { return }
            try await client.from("profiles").update(Patch(display_name: name)).eq("id", value: id).execute()
        } catch {}
    }

    static func authMessage(_ error: Error) -> String {
        guard let auth = error as? AuthError else { return "We couldn’t complete that. Check your connection and try again." }
        switch auth.errorCode {
        case .invalidCredentials: return "That email and password don’t match."
        case .emailNotConfirmed: return "Confirm your email, then log in."
        case .emailExists, .userAlreadyExists: return "An account with that email already exists. Log in instead."
        case .weakPassword: return "Use a longer password with a mix of characters."
        case .validationFailed: return "Enter a valid email address."
        case .overRequestRateLimit, .overEmailSendRateLimit: return "Too many attempts. Wait a moment and try again."
        case .userBanned: return "This account can’t sign in."
        case .unknown:
            let text = auth.message.trimmingCharacters(in: .whitespacesAndNewlines)
            if (1...160).contains(text.count), !text.localizedCaseInsensitiveContains("token") { return text }
            return "We couldn’t complete that. Check your connection and try again."
        default: return "We couldn’t complete that. Check your connection and try again."
        }
    }

    func prepare(_ request: ASAuthorizationAppleIDRequest) {
        nonce = UUID().uuidString + UUID().uuidString
        request.nonce = SHA256.hash(data: Data(nonce.utf8)).map { String(format:"%02x",$0) }.joined()
    }

    func authenticate(_ result: Result<ASAuthorization, Error>, resumeOnboarding: Bool) async -> Bool {
        guard !busy else { return false }
        busy = true
        authFeedback = nil
        defer { busy = false }
        do {
            let authorization = try result.get()
            guard let client, let credential = authorization.credential as? ASAuthorizationAppleIDCredential,
                  let data = credential.identityToken, let token = String(data:data, encoding:.utf8) else {
                message = "Apple sign-in is unavailable. Check the app configuration and try again."; return false
            }
            let session = try await client.auth.signInWithIdToken(credentials:.init(provider:.apple,idToken:token,nonce:nonce))
            try await continueAfterSession(session, client, resumeOnboarding: resumeOnboarding)
            return authFeedback == nil
        } catch {
            if (error as NSError).code != ASAuthorizationError.canceled.rawValue { message = "We couldn’t finish sign-in. Your draft is saved. Try again." }
            return false
        }
    }

    func authenticateWithGoogle(resumeOnboarding: Bool) async -> Bool {
        guard !busy else { return false }
        guard let client, googleReady != false else {
            message = "Google sign-in is currently unavailable. You can continue with email."
            return false
        }
        busy = true
        authFeedback = nil
        defer { busy = false }
        do {
            let session = try await client.auth.signInWithOAuth(
                provider: .google,
                redirectTo: Self.authRedirect
            )
            try await continueAfterSession(session, client, resumeOnboarding: resumeOnboarding)
            return authFeedback == nil
        } catch {
            if (error as? ASWebAuthenticationSessionError)?.code != .canceledLogin {
                message = "We couldn’t finish Google sign-in. Try again or continue with email."
            }
            return false
        }
    }

    private func finish(_ id: UUID, _ client: SupabaseClient) async throws {
        guard !confirmed else { return }
        struct Values: Encodable {
            let goal, start_day, reward_zone, intention, sanctuary: String
            let weekly_target: Int
            let signed: Bool
            let arrival, age_band, struggle_span, last_episode, aim: String?
            let guardian_ack: Bool
            let urge_times, urge_triggers: [String]
        }
        let signed = !draft.ink.isEmpty
        if signed {
            let drawing = try PKDrawing(data:draft.ink)
            let scale = max(UITraitCollection.current.displayScale, 2)
            let rendered = drawing.image(from:drawing.bounds.insetBy(dx:-8,dy:-8),scale:scale)
            guard let png = rendered.pngData() else { throw CocoaError(.fileWriteUnknown) }
            try await client.storage.from("signatures").upload(id.uuidString.lowercased()+"/commitment.png",data:png,options:.init(contentType:"image/png",upsert:true))
        }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier:"en_US_POSIX"); formatter.timeZone = TimeZone(identifier:draft.zone); formatter.dateFormat = "yyyy-MM-dd"
        let intention = Self.storedIntention(draft.intention)
        let values = Values(
            goal: draft.readyToSign ? draft.practiceGoal : draft.goal,
            start_day: formatter.string(from: draft.start),
            reward_zone: draft.zone,
            intention: intention,
            sanctuary: draft.sanctuary.rawValue,
            weekly_target: draft.readyToSign ? draft.practiceTarget : draft.target,
            signed: signed,
            arrival: draft.arrival.isEmpty ? nil : draft.arrival,
            age_band: ["13_15", "16_17", "18_24", "25_34", "35_plus"].contains(draft.ageBand) ? draft.ageBand : nil,
            struggle_span: draft.struggle.isEmpty ? nil : draft.struggle,
            last_episode: draft.lastEpisode.isEmpty ? nil : draft.lastEpisode,
            aim: draft.aim.isEmpty ? nil : draft.aim,
            guardian_ack: draft.guardianAck,
            urge_times: draft.urgeTimes,
            urge_triggers: draft.triggers)
        do {
            try await client.rpc("finish_onboarding", params: values).execute()
        } catch {
            struct Legacy: Encodable { let goal, start_day, reward_zone, intention: String; let weekly_target: Int; let signed: Bool }
            try await client.rpc("finish_onboarding", params: Legacy(goal: values.goal, start_day: values.start_day, reward_zone: values.reward_zone, intention: values.intention, weekly_target: values.weekly_target, signed: values.signed)).execute()
        }
        AppearanceSettings.live.sanctuary = draft.sanctuary
        await applyName(id, client)
        confirmed = true
        enter()
    }

    struct PactRecord: Decodable {
        let intention: String
        let completedAt: String
        let signaturePath: String?
        enum CodingKeys: String, CodingKey {
            case intention
            case completedAt = "completed_at"
            case signaturePath = "signature_path"
        }
    }

    func pact() async throws -> PactRecord? {
        guard confirmed, let client else { return nil }
        let rows: [PactRecord] = try await client.from("commitments")
            .select("intention,completed_at,signature_path")
            .limit(1)
            .execute()
            .value
        return rows.first
    }

    private func storedSanctuary(_ id: UUID, _ client: SupabaseClient) async -> SanctuaryID? {
        struct Row: Decodable { let sanctuary_theme: String }
        do {
            let row: Row = try await client.from("profiles").select("sanctuary_theme").eq("id", value: id).single().execute().value
            return SanctuaryID(rawValue: row.sanctuary_theme)
        } catch {
            return nil
        }
    }

    static func storedIntention(_ value: String) -> String {
        let filtered = value.unicodeScalars.filter { $0.value >= 32 || $0 == "\n" || $0 == "\t" }
        let text = String(String.UnicodeScalarView(filtered)).trimmingCharacters(in: .whitespacesAndNewlines)
        return text.count > 280 ? String(text.prefix(280)) : text
    }

    #if DEBUG
    private static var debugMoment: Moment? {
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-onboardingWelcome") { return .welcome }
        if args.contains("-onboardingQuestions") { return .interview }
        if args.contains("-onboardingBridge") { return .bridge }
        if args.contains("-onboardingPact") { return .commitment }
        if args.contains("-onboardingHero") { return .bridge }
        if args.contains("-onboardingTour") { return .tour }
        if args.contains("-onboardingAccount") { return .account }
        return nil
    }
    #endif

    func enter() {
        guard confirmed || preview else { return }
        if preview { ProfileStore.rememberPreview(draft) }
        setHome(true)
        if confirmed {
            if draft.sealed, let owner = recordingOwner {
                let key = "Pact.Loopi.Studio." + owner
                if UserDefaults.standard.dictionary(forKey: key) == nil {
                    UserDefaults.standard.set(["Colors": draft.loopiColor], forKey: key)
                }
                let nickname = draft.loopiNickname.trimmingCharacters(in: .whitespacesAndNewlines)
                if !nickname.isEmpty {
                    UserDefaults.standard.set(String(nickname.prefix(20)), forKey: "Pact.Loopi.Name." + owner)
                }
            }
            let times = draft.supportReminderMinutes
            if !times.isEmpty {
                let owner = recordingOwner
                Task {
                    _ = await PactReminders.requestAccess()
                    guard confirmed, recordingOwner == owner else { return }
                    await PactReminders.applySupport(times)
                }
            }
            draft = JourneyDraft()
        }
    }

    private func setHome(_ value: Bool) {
        let reduce = AppearanceSettings.live.reduceMotion || UIAccessibility.isReduceMotionEnabled
        withAnimation(.easeInOut(duration: reduce ? 0.15 : 0.65)) { home = value }
    }
}

private struct AuthProjectSettings: Decodable {
    struct External: Decodable {
        let apple: Bool
        let google: Bool?
    }
    let external: External
    let mailer_autoconfirm: Bool?
}
