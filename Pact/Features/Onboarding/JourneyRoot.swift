import SwiftUI
import AuthenticationServices
import PencilKit

struct JourneyRoot: View {
    @State private var appearance = AppearanceSettings.live
    @State private var journey = Journey()
    @Environment(\.accessibilityReduceMotion) private var reduce
    private var calm: Bool { reduce || appearance.reduceMotion }
    var body: some View {
        ZStack {
            Ink.night.ignoresSafeArea()
            if journey.restoring { ProgressView() }
            else if journey.home { PactShell().environment(journey).transition(.opacity) }
            else { ArrivalView(journey: journey) }
        }
        .environment(appearance)
        .task {
            journey.startAuthWatch()
            await journey.restore()
        }
        .onOpenURL { journey.open($0) }
        .animation(.easeInOut(duration: calm ? 0.15 : 0.65), value: journey.home)
    }
}

let promise = "Today, I choose to take a step toward the person I want to become."

struct ArrivalView: View {
    @Bindable var journey: Journey
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(AppearanceSettings.self) private var appearance
    private var calm: Bool { reduce || appearance.reduceMotion }
    @ScaledMetric(relativeTo: .largeTitle) private var displaySize = 49
    @State private var returning = false
    @State private var signing = false
    @State private var sealing = false
    private var moment: Moment { journey.draft.moment }
    private var immersive: Bool { moment == .welcome }
    private var pageAlignment: Alignment {
        if moment == .account || moment == .sanctuaryChoice || moment == .entrance { return .top }
        return immersive ? .bottom : .center
    }
    private func pageFills(_ height: CGFloat) -> Bool {
        moment != .account && moment != .sanctuaryChoice && moment != .entrance && height > 0
    }
    private var previous: Moment {
        switch moment {
        case .avatar: return .sanctuaryChoice
        case .sanctuaryIntro: return .commitment
        case .sanctuaryChoice: return .sanctuaryIntro
        default: return Moment(rawValue: moment.rawValue - 1) ?? .welcome
        }
    }
    private func advance(_ next: Moment) {
        withAnimation(.easeInOut(duration: calm ? 0.15 : 0.42)) { journey.draft.moment = next }
    }
    private func beginJourney() {
        var next = journey.draft
        next.sealed = true
        if next.sealedOn == nil { next.sealedOn = .now }
        next.intention = Journey.storedIntention(next.intention)
        next.moment = .sanctuaryIntro
        withAnimation(.easeInOut(duration: calm ? 0.15 : 0.42)) {
            journey.draft = next
            sealing = false
        }
    }
    var body: some View {
        ZStack {
            if immersive {
                GeometryReader { g in
                    Image("Threshold").resizable().scaledToFill()
                        .frame(width: g.size.width,height: g.size.height).clipped()
                        .overlay(LinearGradient(colors:[.black.opacity(0.22),.clear,Ink.night.opacity(0.92)],startPoint:.top,endPoint:.bottom))
                }.ignoresSafeArea().transition(.opacity)
            } else if moment == .introduction {
                IntentionAtmosphere()
            } else if moment == .sanctuaryIntro {
                SanctuaryIntroAtmosphere()
            }
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text("Pact").font(.title2.weight(.semibold)).tracking(-1)
                    Spacer()
                    if !sealing && moment != .welcome && moment != .entrance {
                        Button("Back") {
                            if returning { returning = false; advance(.welcome); return }
                            advance(previous)
                        }.disabled(journey.busy)
                    }
                }.padding(.bottom, 14)
                GeometryReader { space in
                ScrollView {
                    VStack(alignment: .leading, spacing: 22) { page }
                        .frame(maxWidth:.infinity,alignment:.leading)
                        .frame(minHeight: pageFills(space.size.height) ? space.size.height : 0, alignment: pageAlignment)
                        .id(moment)
                        .transition(calm ? .opacity : .opacity.combined(with:.offset(y:8)))
                }.scrollIndicators(.hidden).scrollDismissesKeyboard(.interactively).scrollDisabled(signing)
                }
                if !sealing { VStack(spacing: 6) { actions }.padding(.top, 16) }
            }.padding(.horizontal, 26).padding(.top, 8).padding(.bottom, 10)
            if sealing {
                PactSealCeremony(signed: !journey.draft.ink.isEmpty, drawing: (try? PKDrawing(data: journey.draft.ink)) ?? PKDrawing(), calm: calm) {
                    beginJourney()
                }
                .ignoresSafeArea()
                .transition(.opacity)
            }
        }.foregroundStyle(Ink.text).tint(Ink.mint)
        .animation(.easeInOut(duration: calm ? 0.18 : 0.34), value: appearance.sanctuary)
        .sensoryFeedback(.selection, trigger: moment)
        .onAppear {
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-onboardingSeal"), !sealing {
                if journey.draft.ink.isEmpty, let sample = sampleSignature() { journey.draft.ink = sample }
                sealing = true
            }
            #endif
        }
        .alert("Pact",isPresented: Binding(get:{ journey.message != nil },set:{ if !$0 { journey.message = nil } })) {
            Button("OK") { journey.message = nil }
        } message: { Text(journey.message ?? "") }
    }
    private func heading(_ title: String) -> some View {
        Text(title).font(.system(size:displaySize,weight:.regular,design:.serif)).tracking(-1.5)
            .fixedSize(horizontal:false,vertical:true).accessibilityAddTraits(.isHeader)
    }
    private func note(_ text: String) -> some View {
        Text(text).font(.body).foregroundStyle(immersive ? Ink.text : Ink.muted).fixedSize(horizontal:false,vertical:true)
    }
    @ViewBuilder private var page: some View {
        switch moment {
        case .welcome:
            heading("A moment of\nyour own.")
            note("Make a private commitment to change your relationship with porn.")
        case .introduction:
            heading("Every change begins\nwith a choice.")
            Text("You don’t have to change everything today. Just decide what matters to you.")
                .font(.body)
                .foregroundStyle(Ink.text.opacity(0.88))
                .fixedSize(horizontal: false, vertical: true)
            intentionField
        case .commitment:
            heading("Your pact.")
            Text(promise).font(.title3).fontDesign(.serif).lineSpacing(3).fixedSize(horizontal: false, vertical: true)
            SignatureCard(ink: $journey.draft.ink, canvasWidth: $journey.draft.inkWidth, canvasHeight: $journey.draft.inkHeight, drawing: $signing)
            note("Signing is optional. This commitment is yours.")
        case .reveal:
            heading("Your pact is sealed.")
            Text("One choice. One day at a time.").font(.body).foregroundStyle(Ink.muted)
        case .sanctuaryIntro:
            heading("Every journey needs a place to begin.")
            Text("Your Sanctuary is a space to return to, reflect, and reconnect with the commitment you've made.")
                .font(.body)
                .foregroundStyle(Ink.text.opacity(0.88))
                .fixedSize(horizontal: false, vertical: true)
            Text("Make it yours.")
                .font(.headline)
        case .sanctuaryChoice:
            heading("Choose your Sanctuary.")
            Text("Find the atmosphere that feels right for you. Your choice will shape the look and feel of your Pact.")
                .font(.body)
                .foregroundStyle(Ink.text.opacity(0.88))
                .fixedSize(horizontal: false, vertical: true)
            SanctuaryChooser(selected: journey.draft.sanctuary, calm: calm, choose: chooseSanctuary)
            SanctuaryHomePreview(theme: appearance.theme)
        case .avatar:
            heading("Your avatar.")
            RoundedRectangle(cornerRadius:24).fill(Ink.surface.gradient).frame(height:180).accessibilityLabel("Reserved avatar space")
            note("Your character will live here. Customization is coming later.")
        case .guide:
            heading("Inside Pact.")
            ForEach([["The Sanctuary","A place to return to, in the atmosphere you chose."],["Your practice","Check in, earn coins from tasks and revisit days in Calendar."],["When you need support","Find coping exercises, blocking tools and private accountability."]], id:\.first) { item in
                VStack(alignment:.leading,spacing:6) { Text(item[0]).font(.headline); note(item[1]) }; Divider()
            }
        case .goal:
            heading("What feels right\nfor you?")
            Picker("Your goal",selection:$journey.draft.goal) { Text("Quit").tag("abstinence"); Text("Cut back").tag("reduction") }.pickerStyle(.segmented)
            if journey.draft.goal == "abstinence" {
                DatePicker("My start date",selection:$journey.draft.start,in: ...Date.now,displayedComponents:.date)
            } else { Stepper("Goal: \(journey.draft.target) porn-free days per week",value:$journey.draft.target,in:1...7) }
            Divider()
            Picker("Daily reset zone",selection:$journey.draft.zone) {
                ForEach(Array(Set(TimeZone.knownTimeZoneIdentifiers + [journey.draft.zone])).sorted(),id:\.self) { Text($0).tag($0) }
            }.pickerStyle(.menu)
            note("Your Pact day resets at midnight in this zone. It stays fixed when you travel.")
            Toggle("I’m 18 or older",isOn:$journey.draft.adult)
        case .account:
            AccountGate(journey: journey)
        case .entrance:
            heading("Your Sanctuary awaits.")
            Text("Your Pact is made. Your space is yours. Now the journey begins.")
                .font(.body)
                .foregroundStyle(Ink.text.opacity(0.88))
                .fixedSize(horizontal: false, vertical: true)
            SanctuaryPortrait(theme: appearance.theme)
            Text(appearance.theme.name)
                .font(.title3.weight(.medium))
            Text(appearance.theme.detail)
                .font(.body)
                .foregroundStyle(Ink.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
    private func primary(_ label: String,_ action: @escaping () -> Void) -> some View {
        Button(action:action) { HStack { Text(label).font(.headline); Spacer(); Image(systemName:"arrow.right") }.padding(.horizontal,22).frame(minHeight:54).contentShape(Rectangle()) }
            .buttonStyle(.plain).foregroundStyle(Ink.night).background(Ink.mint,in:Capsule())
    }
    @ViewBuilder private var actions: some View {
        switch moment {
        case .welcome:
            primary("Begin") { advance(.introduction) }
            Button("I already have a Pact") { returning = true; advance(.account) }.frame(minHeight:44)
        case .introduction:
            primary("Continue") { advance(.commitment) }
        case .commitment:
            primary("Sign my pact") { sealing = true }
                .disabled(journey.draft.ink.isEmpty)
                .opacity(journey.draft.ink.isEmpty ? 0.5 : 1)
            Button("Continue without signing") {
                journey.draft.ink = Data()
                sealing = true
            }
            .frame(minHeight: 44)
        case .reveal:
            primary("Continue") { beginJourney() }
        case .sanctuaryIntro:
            primary("Choose My Sanctuary") { advance(.sanctuaryChoice) }
        case .sanctuaryChoice:
            primary("Continue") { advance(.avatar) }
        case .account:
            EmptyView()
        case .entrance:
            primary("Enter My Sanctuary") { enterSanctuary() }
        default:
            primary(moment == .goal ? "Continue to account" : "Continue") { advance(Moment(rawValue: moment.rawValue+1) ?? .entrance) }
                .disabled(moment == .goal && !journey.draft.adult)
                .opacity(moment == .goal && !journey.draft.adult ? 0.5 : 1)
            if moment == .avatar { Button("Skip tour") { advance(.goal) }.frame(minHeight:44) }
        }
    }

    private var intentionField: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("What are you choosing to change?")
                    .font(.subheadline.weight(.medium))
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                Text("Optional")
                    .font(.caption)
                    .foregroundStyle(Ink.muted)
            }
            TextField("A few private words, or leave this blank", text: $journey.draft.intention, axis: .vertical)
                .lineLimit(3...6)
                .font(.body)
                .onChange(of: journey.draft.intention) { _, value in
                    let refined = refinedIntention(value)
                    if refined != value { journey.draft.intention = refined }
                }
            Text("\(journey.draft.intention.count)/280")
                .font(.caption)
                .foregroundStyle(Ink.muted)
                .monospacedDigit()
        }
        .padding(16)
        .background(Ink.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Ink.line, lineWidth: 1))
        .overlay(alignment: .leading) {
            Capsule().fill(Ink.mint.opacity(0.7)).frame(width: 2).padding(.vertical, 18)
        }
    }

    #if DEBUG
    private func sampleSignature() -> Data? {
        let points = (0...12).map { index -> PKStrokePoint in
            let t = CGFloat(index) / 12
            return PKStrokePoint(location: CGPoint(x: 40 + t * 170, y: 64 - sin(t * .pi) * 24), timeOffset: TimeInterval(t), size: CGSize(width: 3, height: 3), opacity: 1, force: 1, azimuth: 0, altitude: .pi / 2)
        }
        let path = PKStrokePath(controlPoints: points, creationDate: .now)
        let pen = PKInk(.pen, color: UIColor(red: 183 / 255, green: 228 / 255, blue: 208 / 255, alpha: 1))
        return PKDrawing(strokes: [PKStroke(ink: pen, path: path)]).dataRepresentation()
    }
    #endif

    private func chooseSanctuary(_ id: SanctuaryID) {
        guard journey.draft.sanctuary != id else { return }
        withAnimation(.easeInOut(duration: calm ? 0.18 : 0.34)) {
            journey.draft.sanctuary = id
            appearance.sanctuary = id
        }
    }

    private func enterSanctuary() {
        if journey.confirmed || journey.preview {
            journey.enter()
        } else {
            advance(.account)
        }
    }

    private func refinedIntention(_ value: String) -> String {
        let filtered = value.unicodeScalars.filter { $0.value >= 32 || $0 == "\n" || $0 == "\t" }
        let text = String(String.UnicodeScalarView(filtered))
        return text.count > 280 ? String(text.prefix(280)) : text
    }
}

private struct IntentionAtmosphere: View {
    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Ink.night))
            context.fill(
                Path(ellipseIn: CGRect(x: -size.width * 0.2, y: size.height * 0.08, width: size.width * 0.85, height: size.height * 0.28)),
                with: .color(Ink.surface.opacity(0.55)))
            context.fill(
                Path(ellipseIn: CGRect(x: size.width * 0.35, y: size.height * 0.62, width: size.width * 0.8, height: size.height * 0.22)),
                with: .color(Ink.card.opacity(0.95)))
            var line = Path()
            line.move(to: CGPoint(x: 36, y: size.height * 0.78))
            line.addLine(to: CGPoint(x: size.width - 36, y: size.height * 0.78))
            context.stroke(line, with: .color(Ink.mint.opacity(0.22)), lineWidth: 1)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
