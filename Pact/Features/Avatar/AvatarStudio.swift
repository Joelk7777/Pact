import SwiftUI
import SceneKit

enum AvatarPart:String, CaseIterable, Identifiable {
    case skin="Skin", eyes="Eyes", hair="Hair", hoodie="Hoodie", cargos="Cargos", shoes="Shoes", pack="Backpack"
    var id:Self { self }
    var region:Int { Self.allCases.firstIndex(of:self).map { [1,3,2,4,5,6,7][$0] } ?? 0 }
    var colors:[(String,UInt32)] {
        switch self {
        case .skin: [("Original",0xEDB792),("Honey",0xCCA072),("Bronze",0xA27150),("Deep",0x714837)]
        case .eyes: [("Amber",0x744429),("Hazel",0x77905F),("Blue",0x6097BB),("Gray",0xA2A8AE)]
        default: [("Original",0x27272C),("Slate",0x526170),("Moss",0x626D50),("Clay",0x916254),("Ivory",0xCBC8BD)]
        }
    }
}

enum AvatarPose: String, Codable, CaseIterable {
    case pockets = "Pockets"
    case relaxed = "Relaxed"
}

struct AvatarLook:Codable,Equatable {
    var colors:[String:Int]=[:]
    var haircut=0
    var eyeShape=0
    var pose:AvatarPose?
}

struct AvatarStudio:View {
    var sanctuary: SanctuaryID
    var active: Bool
    @Environment(Journey.self) private var journey
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(AppearanceSettings.self) private var appearance
    @State private var part=AvatarPart.skin
    @State private var look=AvatarLook()
    #if DEBUG
    @State private var angle=Double(ProcessInfo.processInfo.environment["PACT_PREVIEW_YAW"] ?? "") ?? 0.0
    #else
    @State private var angle=0.0
    #endif
    #if DEBUG
    @State private var face=ProcessInfo.processInfo.environment["PACT_PREVIEW_FACE"] == "1"
    #else
    @State private var face=false
    #endif
    @State private var editingPose=false
    @State private var dragOrigin:Double?
    @State private var stagePulse = false
    @State private var idleSway = 0.0
    private var calm: Bool { reduceMotion || appearance.reduceMotion }
    private var key:String { "Pact.Avatar."+(journey.recordingOwner ?? "local") }
    private var displayYaw: Double {
        guard active, !calm, dragOrigin == nil else { return angle }
        return angle + idleSway
    }
    var body:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:14) {
                HStack { Text("Avatar studio").font(.largeTitle).fontDesign(.serif);Spacer();CoinBalance() }
                ZStack(alignment:.bottomTrailing) {
                    AvatarStage(look:look,yaw:displayYaw,close:face,active:active)
                        .frame(height:face ? 350:385).background(RadialGradient(colors:[Color(white:0.25),Ink.night],center:.center,startRadius:12,endRadius:235))
                        .scaleEffect(stagePulse ? 0.965 : 1)
                        .contentShape(Rectangle())
                        .gesture(DragGesture(minimumDistance:3).onChanged { v in
                            if dragOrigin==nil { dragOrigin=angle }
                            angle=(dragOrigin ?? angle)+Double(v.translation.width)*0.013
                        }.onEnded { _ in
                            dragOrigin=nil
                            let quarterTurn=Double.pi/2
                            let nearest=(angle/quarterTurn).rounded()*quarterTurn
                            if abs(nearest-angle)<0.075 { angle=nearest }
                        })
                        .accessibilityLabel("Standing avatar. Use the angle controls to rotate.")
                    Button(face ? "Full body":"Face detail") { face.toggle() }.font(.caption).buttonStyle(.bordered)
                }
                HStack { ForEach(["Front","Side","Back","Other side"],id:\.self) { label in
                    Button(label) {
                        withAnimation(.spring(response: 0.42, dampingFraction: 0.82)) {
                            angle=Double(["Front","Side","Back","Other side"].firstIndex(of:label)!) * .pi/2
                        }
                        acknowledgeChange()
                    }
                        .font(.caption).frame(maxWidth:.infinity,minHeight:40)
                } }
                Divider()
                ScrollView(.horizontal,showsIndicators:false) { HStack {
                    Button("Pose") { editingPose=true;face=false;acknowledgeChange() }
                        .buttonStyle(.bordered).tint(editingPose ? Ink.mint:Ink.muted)
                    ForEach(AvatarPart.allCases) { p in
                    Button(p.rawValue) {
                        editingPose=false;part=p;face = p == .eyes || p == .hair
                        withAnimation(.spring(response: 0.42, dampingFraction: 0.82)) { angle=0 }
                        acknowledgeChange()
                    }
                        .buttonStyle(.bordered).tint(!editingPose && part==p ? Ink.mint:Ink.muted)
                }
                } }
                if editingPose {
                    Picker("Pose", selection: Binding(get: { look.pose ?? .pockets }, set: {
                        look.pose=$0
                        acknowledgeChange()
                    })) {
                        ForEach(AvatarPose.allCases,id:\.self) { Text($0.rawValue).tag($0) }
                    }.pickerStyle(.segmented)
                } else {
                HStack { ForEach(part.colors.indices,id:\.self) { i in
                    let entry=part.colors[i]
                    let chosen = (look.colors[part.rawValue] ?? 0)==i
                    Button {
                        look.colors[part.rawValue]=i
                        acknowledgeChange()
                    } label:{
                        Circle().fill(Color(rgb:Int(entry.1))).frame(width:34,height:34)
                            .overlay(Circle().stroke(chosen ? Ink.text:Ink.line,lineWidth:chosen ? 2.5 : 2))
                            .scaleEffect(chosen ? 1.12 : 1)
                            .frame(width:44,height:44)
                    }
                    .buttonStyle(AvatarSwatchStyle())
                    .accessibilityLabel(entry.0).accessibilityAddTraits(chosen ? .isSelected:[])
                    .animation(.spring(response: 0.32, dampingFraction: 0.7), value: chosen)
                } }
                if part == .eyes { Picker("Eye shape",selection:Binding(get:{look.eyeShape},set:{look.eyeShape=$0;acknowledgeChange()})) {Text("Original").tag(0);Text("Almond").tag(1);Text("Round").tag(2)}.pickerStyle(.segmented) }
                if part == .hair { Picker("Hair shape",selection:Binding(get:{look.haircut},set:{look.haircut=$0;acknowledgeChange()})) {Text("Tousled").tag(0);Text("Cropped").tag(1);Text("Fuller").tag(2)}.pickerStyle(.segmented) }
                }
            }.padding(.horizontal,20).padding(.vertical,14)
        }.background(sanctuary.theme.background).task(id:key) {
            look=UserDefaults.standard.data(forKey:key).flatMap { try? JSONDecoder().decode(AvatarLook.self,from:$0) } ?? AvatarLook()
        }.onChange(of:look) { _,new in UserDefaults.standard.set(try? JSONEncoder().encode(new),forKey:key) }
        .onChange(of: active) { _, isActive in
            if isActive { startIdle() } else { idleSway = 0 }
        }
        .onAppear { if active { startIdle() } }
        .sensoryFeedback(.selection, trigger: look)
    }

    private func acknowledgeChange() {
        guard !calm else { return }
        withAnimation(.spring(response: 0.28, dampingFraction: 0.62)) { stagePulse = true }
        withAnimation(.spring(response: 0.38, dampingFraction: 0.72).delay(0.05)) { stagePulse = false }
    }

    private func startIdle() {
        guard !calm else { return }
        idleSway = -0.04
        withAnimation(.easeInOut(duration: 2.6).repeatForever(autoreverses: true)) {
            idleSway = 0.04
        }
    }
}

private struct AvatarSwatchStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.86 : 1)
            .animation(.spring(response: 0.22, dampingFraction: 0.55), value: configuration.isPressed)
    }
}
