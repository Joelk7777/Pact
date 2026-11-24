// Offline import step. The app loads the compiled SceneKit geometry directly.
import AppKit
import SceneKit

let folder = URL(fileURLWithPath: CommandLine.arguments[1])
func data(_ name: String) throws -> Data {
    try Data(contentsOf: folder.appendingPathComponent(name))
}
func sources(prefix: String) throws -> [SCNGeometrySource] {
    try [("positions", SCNGeometrySource.Semantic.vertex, 3), ("normals", .normal, 3), ("uv", .texcoord, 2), ("detail", .texcoord, 2)].map { name, semantic, dimension in
        let bytes = try data(prefix + name)
        return SCNGeometrySource(data: bytes, semantic: semantic, vectorCount: bytes.count / (4 * dimension),
                                 usesFloatComponents: true, componentsPerVector: dimension, bytesPerComponent: 4,
                                 dataOffset: 0, dataStride: 4 * dimension)
    }
}
let scene = SCNScene()
func add(_ name: String, sources: [SCNGeometrySource], indices: Data) {
    let element = SCNGeometryElement(data: indices, primitiveType: .triangles, primitiveCount: indices.count / 12, bytesPerIndex: 4)
    let node = SCNNode(geometry: SCNGeometry(sources: sources, elements: [element]))
    node.name = name
    scene.rootNode.addChildNode(node)
}
let shared = try sources(prefix: "")
try add("StandingAvatar", sources: shared, indices: data("indices"))
try add("Pockets", sources: shared, indices: data("pocket"))
try add("Relaxed", sources: sources(prefix: "relaxed-"), indices: data("relaxed-indices"))
guard scene.write(to: URL(fileURLWithPath: CommandLine.arguments[2]), options: nil, delegate: nil, progressHandler: nil)
else { fatalError("Could not write SceneKit asset") }
