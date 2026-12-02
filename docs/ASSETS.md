# Asset provenance and model authoring

The owner approved the generated Passing Game character roster and dual-camera Indian-neighborhood concept on December 1, 2026. These images are design references. They are not photos, extracted commercial characters, engine screenshots or completed 3D assets.

The playable meshes in `assets/characters/*.glb` are original geometry authored by `tools/art/build_characters.py` using Blender's mesh/curve/armature APIs. No external meshes, texture packs, commercial character models, motion-capture clips or vendor downloads are incorporated. The first modeled interpretation preserves the roster names, outfit colors, hair silhouettes and Sai's female design; it is simpler than the illustrated concept board and is open to further art refinement.

Each GLB includes a shared 13-bone rig and original keyed Idle, Run and Jump animations. Models have about 7,000–8,500 triangles each, use flat-color PBR materials and require no image textures. `assets/characters/manifest.json` records identity, palette, type, triangle count and source. Appearance is cosmetic.

Rebuild all ten with Blender 4.3.2:

```sh
blender -b --python tools/art/build_characters.py -- /absolute/path/to/PASSingGame
```

All courtyard geometry, icon and synthesized cue tones are original project content. Godot engine and bundled dependency notices are distributed in `web/GODOT-NOTICES.txt` and copied into the web build. Godot/Blender tools retain their own licenses; no export templates or editor binaries are committed. This provenance record does not promise legal exclusivity of generated concept imagery.

The December 2 HUD target badge (`assets/ui/active_target.svg`) is original vector UI artwork. Dust, paving and foliage textures are original seeded 128 × 128 images generated once by `arena.gd`, with mipmaps and shared materials. No external texture files or licenses were added.
