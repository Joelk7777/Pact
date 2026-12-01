import SwiftUI
import PencilKit

struct InkPad: UIViewRepresentable {
    @Binding var ink: Data
    @Binding var canvasWidth: Double
    @Binding var canvasHeight: Double
    @Binding var drawing: Bool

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
        applyAppearance(canvas)
        canvas.drawingPolicy = .anyInput
        canvas.isScrollEnabled = false
        if let stored = try? PKDrawing(data: ink) { canvas.drawing = whitened(stored) }
        canvas.delegate = context.coordinator
        canvas.onLayout = { context.coordinator.fit($0) }
        canvas.accessibilityLabel = "Signature area"
        return canvas
    }

    func updateUIView(_ canvas: SignatureCanvas, context: Context) {
        context.coordinator.parent = self
        applyAppearance(canvas)
        if ink.isEmpty, !canvas.drawing.strokes.isEmpty { canvas.drawing = PKDrawing() }
        context.coordinator.fit(canvas)
    }

    /// Dark mode inverts PencilKit ink, so a white pen draws black. A light canvas keeps the stroke white on black paper.
    private func applyAppearance(_ canvas: SignatureCanvas) {
        canvas.overrideUserInterfaceStyle = .light
        canvas.backgroundColor = UIColor(PactPalette.surface)
        canvas.isOpaque = true
        canvas.tool = PKInkingTool(.pen, color: UIColor(PactPalette.ivory), width: 3.2)
    }

    private func whitened(_ drawing: PKDrawing) -> PKDrawing {
        PKDrawing(strokes: drawing.strokes.map { stroke in
            PKStroke(ink: PKInk(.pen, color: UIColor(PactPalette.ivory)), path: stroke.path, transform: stroke.transform, mask: stroke.mask)
        })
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

struct LoopiTransformation: View {
    let drawing: PKDrawing
    let calm: Bool
    let done: () -> Void
    @State private var complete = false
    @State private var calmStage = 18
    @State private var trace: CGFloat = 0

    var body: some View {
        ZStack {
            OnboardingScene()
            VStack(spacing: 8) {
                BecomingLoopi(stage: calm ? calmStage : 3, calm: calm, waving: true)
                    .frame(height: 260)
                ZStack {
                    if !drawing.strokes.isEmpty {
                        SignatureMark(drawing: drawing, color: OnboardingScene.ivory)
                            .frame(width: 140, height: 52)
                            .opacity(calm || complete ? 0 : 1)
                    }
                    if !calm {
                        Path { path in
                            path.move(to: CGPoint(x: 74, y: 61))
                            path.addQuadCurve(to: CGPoint(x: 90, y: 0), control: CGPoint(x: 136, y: 26))
                        }
                        .trim(from: max(0, trace-0.48), to: trace)
                        .stroke(OnboardingScene.gold, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                        .frame(width: 160, height: 65)
                        .opacity(complete ? 0 : 1)
                    }
                }
                Text("Your promise, brought to life.")
                    .font(.title).fontDesign(.serif)
                    .multilineTextAlignment(.center)
                    .opacity(complete || calm ? 1 : 0)
            }
            .padding(24)
        }
        .sensoryFeedback(.success, trigger: complete)
        .task {
            do {
                if calm {
                    try await Task.sleep(for: .milliseconds(650))
                    calmStage = 19
                    try await Task.sleep(for: .milliseconds(700))
                    calmStage = 4
                    try await Task.sleep(for: .milliseconds(700))
                    calmStage = 4
                } else {
                    withAnimation(.easeInOut(duration: 1.5)) { trace = 1 }
                    try await Task.sleep(for: .milliseconds(2260))
                    withAnimation(.easeOut(duration: 0.3)) { complete = true }
                }
                try await Task.sleep(for: .milliseconds(calm ? 800 : 1050))
                done()
            } catch { return }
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
