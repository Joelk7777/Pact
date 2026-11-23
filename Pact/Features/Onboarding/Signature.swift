import SwiftUI
import PencilKit

struct SignatureCard: View {
    @Binding var ink: Data
    @Binding var canvasWidth: Double
    @Binding var canvasHeight: Double
    @Binding var drawing: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "pencil.tip")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Ink.stroke.opacity(0.8))
                SectionCaption(text: "Sign your pact")
                Spacer(minLength: 8)
                Button("Clear") { ink = Data() }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(ink.isEmpty ? Ink.muted.opacity(0.45) : Ink.muted)
                    .disabled(ink.isEmpty)
                    .accessibilityLabel("Clear signature")
            }
            ZStack(alignment: .bottom) {
                InkPad(ink: $ink, canvasWidth: $canvasWidth, canvasHeight: $canvasHeight, drawing: $drawing, accent: Ink.mint, paper: Ink.card)
                Rectangle()
                    .fill(Ink.line)
                    .frame(height: 1)
                    .padding(.horizontal, 18)
                    .padding(.bottom, 28)
                    .allowsHitTesting(false)
            }
            .frame(height: 148)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .padding(16)
        .background(Ink.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Ink.line, lineWidth: 1))
    }
}

struct InkPad: UIViewRepresentable {
    @Binding var ink: Data
    @Binding var canvasWidth: Double
    @Binding var canvasHeight: Double
    @Binding var drawing: Bool
    var accent: Color
    var paper: Color

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, PKCanvasViewDelegate {
        var parent: InkPad
        var fitted: CGSize
        init(_ parent: InkPad) {
            self.parent = parent
            fitted = CGSize(width: parent.canvasWidth, height: parent.canvasHeight)
        }

        func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
            parent.ink = canvasView.drawing.strokes.isEmpty ? Data() : canvasView.drawing.dataRepresentation()
        }

        func canvasViewDidBeginUsingTool(_ canvasView: PKCanvasView) { parent.drawing = true }
        func canvasViewDidEndUsingTool(_ canvasView: PKCanvasView) { parent.drawing = false }

        func fit(_ canvas: SignatureCanvas) {
            let size = canvas.bounds.size
            guard size.width > 24, size.height > 24 else { return }
            guard abs(fitted.width - size.width) > 0.5 || abs(fitted.height - size.height) > 0.5 else { return }
            let previous = fitted
            fitted = size
            if previous.width > 24, !canvas.drawing.strokes.isEmpty {
                canvas.drawing = scaled(canvas.drawing, from: previous, to: size)
            }
            DispatchQueue.main.async {
                guard abs(self.parent.canvasWidth - size.width) > 0.5 || abs(self.parent.canvasHeight - size.height) > 0.5 else { return }
                self.parent.canvasWidth = size.width
                self.parent.canvasHeight = size.height
            }
        }

        private func scaled(_ drawing: PKDrawing, from: CGSize, to: CGSize) -> PKDrawing {
            let transform = CGAffineTransform(scaleX: to.width / from.width, y: to.height / from.height)
            return PKDrawing(strokes: drawing.strokes.map { stroke in
                PKStroke(ink: stroke.ink, path: stroke.path, transform: stroke.transform.concatenating(transform), mask: stroke.mask)
            })
        }
    }

    func makeUIView(context: Context) -> SignatureCanvas {
        let canvas = SignatureCanvas()
        canvas.overrideUserInterfaceStyle = .dark
        canvas.tool = PKInkingTool(.pen, color: UIColor(accent), width: 2.6)
        canvas.backgroundColor = UIColor(paper)
        canvas.isOpaque = true
        canvas.drawingPolicy = .anyInput
        canvas.isScrollEnabled = false
        if let stored = try? PKDrawing(data: ink) { canvas.drawing = stored }
        canvas.delegate = context.coordinator
        canvas.onLayout = { context.coordinator.fit($0) }
        canvas.accessibilityLabel = "Signature area"
        return canvas
    }

    func updateUIView(_ canvas: SignatureCanvas, context: Context) {
        context.coordinator.parent = self
        canvas.tool = PKInkingTool(.pen, color: UIColor(accent), width: 2.6)
        canvas.backgroundColor = UIColor(paper)
        if ink.isEmpty, !canvas.drawing.strokes.isEmpty { canvas.drawing = PKDrawing() }
        context.coordinator.fit(canvas)
    }
}

final class SignatureCanvas: PKCanvasView {
    var onLayout: ((SignatureCanvas) -> Void)?

    override func didMoveToWindow() {
        super.didMoveToWindow()
        DispatchQueue.main.async { self.claimScroll() }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        onLayout?(self)
    }

    private func claimScroll() {
        var view = superview
        while let current = view {
            if let scroll = current as? UIScrollView {
                scroll.panGestureRecognizer.require(toFail: drawingGestureRecognizer)
                return
            }
            view = current.superview
        }
    }
}

struct SignatureMark: View {
    let drawing: PKDrawing
    var color: Color? = nil

    var body: some View {
        Canvas { context, size in
            let bounds = drawing.bounds.insetBy(dx: -8, dy: -8)
            guard bounds.width > 1, bounds.height > 1 else { return }
            let scale = min(size.width / bounds.width, size.height / bounds.height)
            context.translateBy(x: (size.width - bounds.width * scale) / 2, y: (size.height - bounds.height * scale) / 2)
            context.scaleBy(x: scale, y: scale)
            context.translateBy(x: -bounds.minX, y: -bounds.minY)
            for stroke in drawing.strokes {
                var path = Path()
                for (index, point) in stroke.path.enumerated() {
                    let location = point.location.applying(stroke.transform)
                    if index == 0 { path.move(to: location) } else { path.addLine(to: location) }
                }
                context.stroke(path, with: .color(color ?? Ink.stroke), style: StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round))
            }
        }
        .accessibilityLabel("Your handwritten signature")
    }
}

struct PactSealCeremony: View {
    var signed: Bool
    var drawing: PKDrawing
    var calm: Bool
    var begin: () -> Void
    @State private var started = Date.now
    @State private var revealButton = false
    @State private var began = false
    @State private var faded = false

    var body: some View {
        ZStack {
            Ink.night.ignoresSafeArea()
            if calm || !signed {
                quiet
            } else {
                TimelineView(.animation(minimumInterval: 1 / 60)) { timeline in
                    ritual(min(3.4, timeline.date.timeIntervalSince(started)))
                }
            }
        }
        .foregroundStyle(Ink.text)
        .task {
            if calm || !signed {
                withAnimation(.easeInOut(duration: calm ? 0.2 : 0.45)) { faded = true }
            }
            try? await Task.sleep(for: .seconds(calm || !signed ? 0.55 : 3.35))
            guard !Task.isCancelled else { return }
            withAnimation(.easeInOut(duration: calm ? 0.15 : 0.35)) { revealButton = true }
        }
        .sensoryFeedback(.success, trigger: revealButton)
    }

    private var quiet: some View {
        VStack(spacing: 18) {
            Spacer()
            sealMark.opacity(faded ? 1 : 0)
            sealedCopy.opacity(faded ? 1 : 0)
            Spacer()
            journeyButton
        }
        .padding(.horizontal, 26)
        .padding(.bottom, 12)
    }

    private func ritual(_ time: Double) -> some View {
        let settle = smooth(time, 0, 0.6)
        let fold = smooth(time, 0.6, 1.4)
        let box = smooth(time, 1.25, 1.75)
        let lower = smooth(time, 1.45, 2.2)
        let lid = smooth(time, 1.75, 2.35)
        let glow = max(0, 1 - abs(time - 2.35) / 0.35)
        let seal = smooth(time, 2.4, 2.95)
        return VStack(spacing: 0) {
            Spacer(minLength: 8)
            ZStack {
                boxView(open: 1 - lid, glow: glow).opacity(box)
                foldingCard(fold: fold)
                    .scaleEffect(1 - 0.46 * fold)
                    .offset(y: (1 - settle) * 36 + lower * 28)
                    .opacity(lower > 0.82 ? 0 : 1 - lower)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 280)
            .background(Color.black.opacity(0.28 * settle).ignoresSafeArea())
            VStack(spacing: 10) {
                sealMark.opacity(seal)
                sealedCopy.opacity(seal)
            }
            .padding(.top, 8)
            Spacer(minLength: 8)
            journeyButton
        }
        .padding(.horizontal, 26)
        .padding(.bottom, 12)
    }

    private func foldingCard(fold: Double) -> some View {
        let angle = fold * 178
        return ZStack(alignment: .top) {
            if fold < 0.02 {
                ZStack(alignment: .bottomLeading) {
                    Ink.card
                    if !drawing.strokes.isEmpty {
                        SignatureMark(drawing: drawing).padding(.horizontal, 22).padding(.bottom, 34)
                    }
                    Rectangle().fill(Ink.line).frame(height: 1).padding(.horizontal, 16).padding(.bottom, 22)
                }
            } else {
                VStack(spacing: 0) {
                    Color.clear.frame(height: 78)
                    cardHalf(showsInk: fold < 0.08)
                }
                cardHalf(showsInk: false)
                    .overlay(Ink.card.opacity(angle > 90 ? 1 : 0))
                    .rotation3DEffect(.degrees(-angle), axis: (x: 1, y: 0, z: 0), anchor: .bottom, perspective: 0.55)
            }
        }
        .frame(width: 280, height: 156)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Ink.line, lineWidth: 1))
        .shadow(color: .black.opacity(0.28), radius: 16, y: 8)
    }

    private func cardHalf(showsInk: Bool) -> some View {
        ZStack(alignment: .bottomLeading) {
            Ink.card
            if showsInk, !drawing.strokes.isEmpty {
                SignatureMark(drawing: drawing).padding(.horizontal, 18).padding(.bottom, 26)
            } else if showsInk {
                Text(promise)
                    .font(.caption)
                    .foregroundStyle(Ink.muted)
                    .padding(16)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
            Rectangle().fill(Ink.line).frame(height: 1).padding(.horizontal, 16).padding(.bottom, 16)
        }
        .frame(height: 78)
        .clipped()
    }

    private func boxView(open: Double, glow: Double) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Ink.card)
                .frame(width: 168, height: 78)
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Ink.line, lineWidth: 1))
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Ink.night)
                .frame(width: 148, height: 18)
                .offset(y: -24)
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color(rgb: 0x121615))
                .frame(width: 168, height: 22)
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Ink.line, lineWidth: 1))
                .rotation3DEffect(.degrees(-68 * open), axis: (x: 1, y: 0, z: 0), anchor: .bottom, perspective: 0.6)
                .offset(y: -40)
            Capsule()
                .fill(Ink.mint)
                .frame(width: 132, height: 2)
                .blur(radius: 1.5)
                .opacity(0.85 * glow)
                .offset(y: -28)
        }
        .shadow(color: .black.opacity(0.35), radius: 18, y: 10)
    }

    private var sealMark: some View {
        Image(systemName: "checkmark")
            .font(.title3.weight(.semibold))
            .foregroundStyle(Ink.night)
            .frame(width: 48, height: 48)
            .background(Ink.mint, in: Circle())
            .accessibilityHidden(true)
    }

    private var sealedCopy: some View {
        VStack(spacing: 8) {
            Text("Your pact is sealed.")
                .font(.system(size: 34, weight: .regular, design: .serif))
                .multilineTextAlignment(.center)
            Text("One choice. One day at a time.")
                .font(.body)
                .foregroundStyle(Ink.muted)
                .multilineTextAlignment(.center)
        }
        .accessibilityElement(children: .combine)
    }

    private var journeyButton: some View {
        Button {
            guard !began else { return }
            began = true
            begin()
        } label: {
            HStack {
                Text("Continue").font(.headline)
                Spacer()
                Image(systemName: "arrow.right")
            }
            .padding(.horizontal, 22)
            .frame(minHeight: 54)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(Ink.night)
        .background(Ink.mint, in: Capsule())
        .opacity(revealButton ? 1 : 0)
        .disabled(!revealButton || began)
        .accessibilityHidden(!revealButton)
    }

    private func smooth(_ time: Double, _ start: Double, _ end: Double) -> Double {
        let amount = min(1, max(0, (time - start) / (end - start)))
        return amount * amount * (3 - 2 * amount)
    }
}
