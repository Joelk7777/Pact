import SwiftUI
import WebKit

struct LoopiLook: Codable, Equatable {
    var color = "Ivory"
    var expression = "Neutral"
    var accessory = "None"
    var motion = "Still"
    var smile = false
}

struct LoopiArtwork: UIViewRepresentable {
    let look: LoopiLook
    let moving: Bool
    var formation: Int? = nil

    private static let document: String = {
        func resource(_ name: String, _ ext: String) -> String {
            guard let url = Bundle.main.url(forResource: name, withExtension: ext),
                  let text = try? String(contentsOf: url, encoding: .utf8) else {
                assertionFailure("Missing Loopi artwork: \(name).\(ext)")
                return ""
            }
            return text
        }
        let studio = resource("index", "html")
        let approvedArtwork: String
        if let start = studio.range(of: "<svg "), let end = studio.range(of: "</svg>"),
           start.lowerBound < end.upperBound {
            approvedArtwork = String(studio[start.lowerBound..<end.upperBound])
        } else {
            approvedArtwork = resource("loopi", "svg")
        }
        return """
        <!doctype html><meta name="viewport" content="width=device-width,initial-scale=1">
        <style>html,body,#stage{height:100%;margin:0}#stage{display:grid;place-items:center;visibility:hidden}svg{width:94%;height:94%}
        \(resource("loopi-motion","css"))</style>
        <div id="stage">\(approvedArtwork)</div><script>\(resource("loopi-art","js"))</script>
        <script>
        const shell = byId("shell");
        const finalOutline = shell.getAttribute("d");
        const coordinates = finalOutline.match(/-?[0-9]+(?:[.][0-9]+)?/g).map(Number);
        const center = [267, 297], radius = 139;
        const angleFor = (x,y) => Math.atan2(y-center[1],x-center[0]);
        const point = angle => [center[0]+radius*Math.cos(angle), center[1]+radius*Math.sin(angle)];
        let angle = angleFor(...coordinates.slice(0,2));
        let circleOutline = "M " + point(angle).join(" ");
        for (let i=2;i<coordinates.length;i+=6) {
          let end = angleFor(coordinates[i+4],coordinates[i+5]);
          while (end < angle-0.0001) end += Math.PI*2;
          const distance = radius * 4/3 * Math.tan((end-angle)/4);
          const startPoint=point(angle), endPoint=point(end);
          circleOutline += " C "+[startPoint[0]-distance*Math.sin(angle),startPoint[1]+distance*Math.cos(angle),
                                   endPoint[0]+distance*Math.sin(end),endPoint[1]-distance*Math.cos(end),...endPoint].join(" ");
          angle=end;
        }
        circleOutline += " Z";
        let lastFormation;
        function formLoopi(stage, moving) {
          document.getElementById("stage").style.visibility="visible";
          if (stage === null || stage === lastFormation) return;
          const previous = lastFormation;
          lastFormation = stage;
          const ribbon=byId("ribbon"), face=byId("face");
          // Question stages count confirmed answers. Signing closes the last gap.
          const answers = stage >= 10 ? stage - 10 : 10;
          const figure = byId("figure");
          const ribbonPath = ribbon.firstElementChild;
          const gap = count => count < 5 ? 100 : Math.max(0, 92 - (count - 5) * 22);
          const round = stage === 0 || answers < 2;
          shell.setAttribute("d", round ? circleOutline : finalOutline);
          face.style.opacity = stage !== 0 && answers >= 1 ? 1 : 0;
          byId("body-outline").style.opacity = round ? 0 : 1;
          const parts = [["rear-arm",2],["resting-right-arm",3],["front-arm",3],
                         ["left-foot",4],["right-foot",4],["ground-shadow",4]];
          for (const [id, threshold] of parts) {
            byId(id).style.opacity = stage !== 0 && answers >= threshold ? 1 : 0;
          }
          ribbon.style.opacity = stage !== 0 && answers >= 5 ? 1 : 0;
          ribbonPath.style.clipPath = "inset(0 " + gap(answers) + "% 0 0)";
          if (stage === 0) {
            figure.style.transformBox = "fill-box";
            figure.style.transformOrigin = "center bottom";
            const greeting = moving
              ? [{scale:"1 1"},{scale:"1.09 .91",offset:.20},{translate:"0 -38px",scale:".95 1.05",offset:.52},
                 {translate:"0 0",scale:"1.06 .95",offset:.8},{scale:"1 1"}]
              : [{scale:"1 1"},{scale:"1.035 .965"},{scale:"1 1"}];
            figure.animate(greeting,{duration:850,delay:250,easing:"ease-in-out"});
          }
          if (stage >= 11 && stage <= 18 && (previous === undefined || stage > previous)) {
            const eyes = [byId("left-eye"), byId("right-eye")];
            eyes.forEach(eye => {
              eye.style.transformBox = "fill-box";
              eye.style.transformOrigin = "center";
              eye.animate([{scale:"1 1"},{scale:"1 .2"},{scale:"1 1"}], {duration:260});
            });
            if (answers >= 5) ribbonPath.animate([
              {clipPath:"inset(0 "+gap(answers-1)+"% 0 0)"},{clipPath:ribbonPath.style.clipPath}
            ], {duration:moving ? 560 : 220,easing:"ease-out"});
            if (!moving) {
              figure.style.transformBox="fill-box";
              figure.style.transformOrigin="center bottom";
              figure.animate([{scale:"1 1"},{scale:"1.04 .96"},{scale:"1 1"}],{duration:520});
            } else {
              figure.style.transformOrigin="center bottom";
              figure.style.transformBox="fill-box";
              figure.animate([{scale:"1 1"},{scale:"1.05 .94",offset:.22},
                {translate:"0 -38px",scale:".98 1.03",offset:.56},{translate:"0 0",scale:"1 1"}],
                {duration:720,easing:"ease-in-out"});
            }
          }
          if(stage!==3) return;
          ribbonPath.animate([{clipPath:"inset(0 26% 0 0)",scale:"1 .94"},
                              {clipPath:"inset(0 0% 0 0)",scale:"1 1"}],
                             {duration:1250,delay:550,easing:"ease-in-out",fill:"backwards"});
          figure.animate([{scale:"1 1"},{scale:"1.035 .96"},{scale:"1 1"}],
                         {duration:650,delay:1650,easing:"ease-in-out"});
          ["left-eye","right-eye"].forEach(id=>byId(id).animate([{scale:"1 1"},{scale:"1 .08"},{scale:"1 1"}],
                                                               {duration:145,delay:2020}));
          byId("mouth").animate([{opacity:0},{opacity:1}],{duration:220,delay:2220,fill:"backwards"});
        }
        </script>
        """
    }()

    final class Coordinator: NSObject, WKNavigationDelegate {
        var desired = LoopiLook()
        var formation: Int?
        var ready = false
        func webView(_ view: WKWebView, didFinish navigation: WKNavigation!) {
            ready = true
            draw(in: view)
        }
        func webViewWebContentProcessDidTerminate(_ view: WKWebView) {
            ready = false
            view.loadHTMLString(LoopiArtwork.document, baseURL: nil)
        }
        func draw(in view: WKWebView) {
            guard ready else { return }
            view.callAsyncJavaScript("drawLoopi(color, expression, accessory, motion, smile); formLoopi(formation, motion !== 'Still')",
                arguments: ["color": desired.color, "expression": desired.expression,
                            "accessory": desired.accessory, "motion": desired.motion, "smile": desired.smile, "formation": formation.map { $0 as Any } ?? NSNull()],
                in: nil, in: .page, completionHandler: nil)
        }
    }
    func makeCoordinator() -> Coordinator { Coordinator() }
    func makeUIView(context: Context) -> WKWebView {
        let view = WKWebView()
        view.isOpaque = false
        view.backgroundColor = .clear
        view.scrollView.isScrollEnabled = false
        view.isUserInteractionEnabled = false
        view.navigationDelegate = context.coordinator
        view.loadHTMLString(Self.document, baseURL: nil)
        return view
    }
    func updateUIView(_ view: WKWebView, context: Context) {
        var next = look
        if !moving { next.motion = "Still" }
        guard next != context.coordinator.desired || formation != context.coordinator.formation else { return }
        context.coordinator.formation = formation
        context.coordinator.desired = next
        context.coordinator.draw(in: view)
    }
}
