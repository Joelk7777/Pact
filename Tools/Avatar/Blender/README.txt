Pact Blender asset refinement

Blender 5.3 CLI and bpy verified. Run refine.py with Blender in background.
Extract.swift reads the existing SceneKit geometry; Package.swift exports Blender-edited
vertex buffers into the application's native SceneKit format. No app rendering code changed.

Original model and both texture atlases are preserved in original/.
PactRefined.blend contains the editable model, packed textures, material, camera and lights.
The application's replacement is Pact/Resources/AvatarArt/StandingAvatar.scn.

Edits: reduced ears, narrowed/raised chin, softened muzzle, fuller cheek plane,
subtle crown sweep/taper, sleeve taper and narrower toe silhouette.
The original triangle indices, vertex counts, node names and both UV sets are unchanged.
StandingColor.png and StandingRegions.png are unchanged, retaining color customization.
The original authored normals are retained to avoid introducing split-mesh shading changes.

validation.json records round-trip checks of all three SceneKit meshes.
This validates customization data preservation, not runtime interaction in the iOS app.

Visual limitation: the inherited facial atlas has visible cheek transitions and flat
painted eye/brow detail. This pass improves geometry but does not fully match the target
reference's facial/hair modeling quality. Preview lighting is a Blender approximation
of the app material, rather than the SceneKit shader itself.
