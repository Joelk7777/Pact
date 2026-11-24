import SceneKit
import Foundation
let scene = try SCNScene(url: URL(fileURLWithPath: CommandLine.arguments[1]))
var result: [[String:Any]] = []
for node in scene.rootNode.childNodes {
 guard let g = node.geometry else { continue }
 var item:[String:Any] = ["name":node.name ?? "Mesh"]
 for (key,semantic) in [("positions",SCNGeometrySource.Semantic.vertex),("normals",.normal),("uv",.texcoord)] {
  let sources = g.sources(for:semantic)
  for (idx,s) in sources.enumerated() {
   var values = [Float]()
   s.data.withUnsafeBytes { raw in
    for i in 0..<s.vectorCount { for j in 0..<s.componentsPerVector {
     values.append(raw.loadUnaligned(fromByteOffset:s.dataOffset+i*s.dataStride+j*s.bytesPerComponent,as:Float.self))
    }}
   }
   item[key == "uv" && idx == 1 ? "detail" : key] = values
  }
 }
 var indices = [UInt32]()
 for e in g.elements { e.data.withUnsafeBytes { raw in
  for i in 0..<(e.primitiveCount*3) {
   indices.append(e.bytesPerIndex == 4 ? raw.loadUnaligned(fromByteOffset:i*4,as:UInt32.self) : UInt32(raw.loadUnaligned(fromByteOffset:i*2,as:UInt16.self)))
  }
 }}
 item["indices"] = indices;result.append(item)
}
try JSONSerialization.data(withJSONObject:result).write(to:URL(fileURLWithPath:CommandLine.arguments[2]))
