# Browser build

Public URL: https://passing-game-3d.vangalayadhuvamshisu.chatgpt.site

Select one of the ten characters, choose to start as chaser or runner, then Play practice. Requires WebGL 2 and WebAssembly in a current browser. WASD/arrows run, Space jumps, right drag/swipe looks, V/Change view switches camera. Touch uses a left joystick and Jump button; landscape is recommended. Avatar/name choices are stored locally.

This edition runs practice with five bots. Native ENet LAN rooms are unavailable on Web. This source revision adds WebSocket URL joining and a dedicated authority; see [server setup](ONLINE.md). The public site has not been updated or connected to a server by this change.

## Rebuild and package

Install Godot 4.7.2 with matching official export templates, then:

```sh
mkdir -p builds/web
godot --headless --path . --export-release Web builds/web/index.html
python3 tools/package_web.py builds/web /absolute/path/to/dist
```

The web preset is single-thread Compatibility; SharedArrayBuffer/cross-origin isolation is not required. Textureless character GLBs are explicitly referenced for inclusion. The packager stores the engine as gzip and supplies a narrowly scoped decompression loader, reducing its 39.5 MB engine binary to about 10.1 MB on the wire. Keep the generated JS, PCK, gzip binary and loader together on the same origin. No CDN Content-Encoding configuration is required.

Godot/dependency notices are included in the static build. Source and published artifact revisions are recorded separately; the hosting checkout retains a matching game-source copy. Public access is managed through Sites.

Version 0.5.0 uses a SHA-256-named game PCK and sets Godot mainPack/fileSizes accordingly. The menu shows v0.5.0 and build.json identifies the matching pack hash. This avoids reusing a cached game-data URL between releases; the engine runtime remains unchanged.
