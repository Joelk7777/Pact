import SceneKit
import SwiftUI

struct AvatarStage:UIViewRepresentable {
    let look:AvatarLook
    let yaw:Double
    let close:Bool
    var active = true

    final class Coordinator {
        let model=SCNNode(), camera=SCNNode()
        var materials=[SCNMaterial]()
        var pockets:SCNNode?
        var relaxed:SCNNode?
        var look:AvatarLook?
    }
    func makeCoordinator()->Coordinator { Coordinator() }
    func makeUIView(context:Context)->SCNView {
        let view=SCNView()
        let scene=SCNScene(), c=context.coordinator
        view.scene=scene;view.backgroundColor = .clear
        view.antialiasingMode = .multisampling2X
        view.rendersContinuously = false
        view.isPlaying = false
        view.preferredFramesPerSecond = 30
        scene.rootNode.addChildNode(c.model);scene.rootNode.addChildNode(c.camera)
        c.camera.camera=SCNCamera();c.camera.camera?.usesOrthographicProjection=true;view.pointOfView=c.camera
        guard let sceneURL = Bundle.main.url(forResource: "StandingAvatar", withExtension: "scn"),
              let asset = try? SCNScene(url: sceneURL),
              let character = asset.rootNode.childNode(withName: "StandingAvatar", recursively: true),
              let geometry = character.geometry else { return view }

        let material = SCNMaterial()
        material.lightingModel = .blinn
        material.specular.contents = UIColor(white: 0.075, alpha: 1)
        material.shininess = 0.18
        material.diffuse.contents = UIImage(named: "StandingColor.png")
        material.diffuse.mipFilter = .linear
        material.diffuse.maxAnisotropy = 4
        material.emission.contents = material.diffuse.contents
        material.emission.mappingChannel = 1
        material.emission.mipFilter = .linear
        material.emission.maxAnisotropy = 4
        let mask = SCNMaterialProperty(contents: UIImage(named: "StandingRegions.png") as Any)
        mask.minificationFilter = .nearest
        mask.magnificationFilter = .nearest
        material.setValue(mask, forKey: "regions")
        material.shaderModifiers = [.surface: Self.tintShader, .geometry: Self.shapeShader]
        c.pockets = asset.rootNode.childNode(withName: "Pockets", recursively: true)
        c.relaxed = asset.rootNode.childNode(withName: "Relaxed", recursively: true)
        for node in [c.pockets, c.relaxed].compactMap({ $0 }) {
            node.geometry?.materials = [material]
            c.model.addChildNode(node)
        }
        geometry.materials = [material]
        c.model.addChildNode(character)
        c.materials = [material]

        let fill = SCNNode()
        fill.light = SCNLight()
        fill.light?.type = .ambient
        fill.light?.intensity = 815
        scene.rootNode.addChildNode(fill)
        let key = SCNNode()
        key.light = SCNLight()
        key.light?.type = .directional
        key.light?.intensity = 405
        key.eulerAngles = SCNVector3(-0.48, -0.42, 0)
        scene.rootNode.addChildNode(key)
        let rim = SCNNode()
        rim.light = SCNLight()
        rim.light?.type = .directional
        rim.light?.intensity = 185
        rim.eulerAngles = SCNVector3(-0.48, 2.4, 0)
        scene.rootNode.addChildNode(rim)
        return view
    }
    private static let shapeShader = """
    uniform float shape;
    uniform float hairVolume;
    #pragma body
    float3 p = _geometry.position.xyz;
    float crown = smoothstep(0.394, 0.465, p.y);
    _geometry.position.y += hairVolume * crown * (p.y - 0.394);
    _geometry.position.xz += hairVolume * 0.34 * crown * p.xz;
    float dx = (abs(p.x) - 0.0205) / 0.014;
    float dy = (p.y - 0.385) / 0.009;
    _geometry.position.y += shape * (p.y - 0.385) * exp(-dx*dx-dy*dy) * smoothstep(0.05,0.067,p.z);
    """
    private static let tintShader = """
    uniform sampler2D regions;
    uniform float3 tone1;
    uniform float3 tone2;
    uniform float3 tone3;
    uniform float3 tone4;
    uniform float3 tone5;
    uniform float3 tone6;
    uniform float3 tone7;
    #pragma body
    float m = texture2D(regions,_surface.diffuseTexcoord).r;
    m = m <= 0.0031308 ? 12.92*m : 1.055*pow(m,1.0/2.4)-0.055;
    float3 base = _surface.diffuse.rgb;
    int region = int(round(m*255.0/30.0));
    // The facial detail follows the second UV channel. Use the original
    // hair/skin boundary so the portrait never covers an overhanging lock.
    float2 detailUV = _surface.emissionTexcoord;
    float3 extra = texture2D(regions,detailUV).rgb;
    extra = mix(12.92*extra,1.055*pow(extra,float3(1.0/2.4))-0.055,step(float3(0.0031308),extra));
    float opacity = (detailUV.x>0.80) ? extra.g : 0.0;
    int detailRegion = int(round(extra.r*255.0/30.0));
    base=mix(base,_surface.emission.rgb,opacity);
    if (opacity>0.45) { region=detailRegion; }
    _surface.emission=float4(0.0);
    float3 tone = region==1 ? tone1 : region==2 ? tone2 : region==3 ? tone3 : region==4 ? tone4 : region==5 ? tone5 : region==6 ? tone6 : region==7 ? tone7 : float3(1.0);
    if (_surface.diffuse.a < 0.45) { discard_fragment(); }
    _surface.diffuse.rgb = base*tone;
    """
    func updateUIView(_ view:SCNView,context:Context) {
        // Keep a light render loop while the tab is open so idle sway stays smooth.
        view.rendersContinuously = active
        view.isPlaying = active
        guard active else { return }
        let c=context.coordinator
        c.model.eulerAngles.y=Float(yaw)
        c.camera.position=SCNVector3(0,close ? 0.377:0,9)
        c.camera.camera?.orthographicScale=close ? 0.128:0.56
        c.relaxed?.isHidden = look.pose != .relaxed
        c.pockets?.isHidden = look.pose == .relaxed
        if c.look != look {
            for mat in c.materials {
                for part in AvatarPart.allCases {
                    let idx=min(max(look.colors[part.rawValue] ?? 0,0),part.colors.count-1)
                    let rgb=part.colors[idx].1,base=part.colors[0].1
                    func ratio(_ shift:UInt32)->Float {
                        pow(Float((rgb>>shift)&255)/Float((base>>shift)&255),1.8)
                    }
                    mat.setValue(NSValue(scnVector3:SCNVector3(ratio(16),ratio(8),ratio(0))),forKey:"tone"+String(part.region))
                }
                mat.setValue(NSNumber(value:[0.0,-0.17,0.18][min(max(look.haircut,0),2)]),forKey:"hairVolume")
                mat.setValue(NSNumber(value:[0.0,-0.55,0.8][min(max(look.eyeShape,0),2)]),forKey:"shape")
            }
            c.look=look
        }
        view.setNeedsDisplay()
    }
}
