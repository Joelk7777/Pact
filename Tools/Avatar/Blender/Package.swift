import SceneKit
import Foundation
let root=URL(fileURLWithPath:CommandLine.arguments[1])
let scene=SCNScene()
for name in ["StandingAvatar","Pockets","Relaxed"] {
 let folder=root.appendingPathComponent("export/"+name)
 var sources=[SCNGeometrySource]()
 for (file,semantic,dim) in [("positions",SCNGeometrySource.Semantic.vertex,3),("normals",.normal,3),("uv",.texcoord,2),("detail",.texcoord,2)] {
  let d=try Data(contentsOf:folder.appendingPathComponent(file))
  sources.append(SCNGeometrySource(data:d,semantic:semantic,vectorCount:d.count/(4*dim),usesFloatComponents:true,componentsPerVector:dim,bytesPerComponent:4,dataOffset:0,dataStride:4*dim))
 }
 let d=try Data(contentsOf:folder.appendingPathComponent("indices"))
 let e=SCNGeometryElement(data:d,primitiveType:.triangles,primitiveCount:d.count/12,bytesPerIndex:4)
 let node=SCNNode(geometry:SCNGeometry(sources:sources,elements:[e]));node.name=name;scene.rootNode.addChildNode(node)
}
guard scene.write(to:URL(fileURLWithPath:CommandLine.arguments[2]),options:nil,delegate:nil,progressHandler:nil) else {fatalError("Export failed")}
print("PACT_SCENEKIT_EXPORT_OK")
