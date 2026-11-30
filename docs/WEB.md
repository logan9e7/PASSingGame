# Browser preview

The 3D practice build is hosted at https://passing-game-3d.vangalayadhuvamshisu.chatgpt.site and is public: anyone with the link can open it.

Use a current browser with WebGL 2 and WebAssembly. Choose Practice, then call a runner. WASD/arrows move; hold the right mouse button and drag to turn the camera. Space jumps, Shift+Space high-jumps, Ctrl slides while moving, and holding C ducks. On touch devices, use landscape, the left joystick, right-side drag and the four movement buttons.

Choose **Customize your avatar** in the menu to preview skin, hair, clothing and accessories. Preferences are saved locally on this device. Orange hurdles can be jumped; purple walls need a high jump; blue gates allow ducking; coral gates require sliding. Stepping blocks support landing and jumping onward.

The browser preview supports practice with bots. Native ENet LAN hosting/joining is intentionally unavailable on Web; browser online multiplayer requires a WebSocket or WebRTC implementation and reachable server. No such service is included in this preview.

## Rebuild

Install Godot 4.7.2 and its matching official export templates, then run:

```sh
mkdir -p builds/web
godot --headless --path . --export-release Web builds/web/index.html
python3 tools/package_web.py builds/web /absolute/path/to/dist
```

`export_presets.cfg` selects a single-thread Compatibility web runtime, so SharedArrayBuffer/cross-origin isolation is not required. The project has no compressed 3D texture assets; mobile VRAM compression is disabled in this preset. The packager stores the engine binary as gzip and supplies a narrowly scoped fetch loader that decompresses only that binary in-browser. This reduces the initial engine download from 39.5 MB to 10.1 MB without requiring CDN Content-Encoding configuration or a large individual uncompressed asset. Keep `index.wasm.gz`, the generated loader, engine JS and PCK together on the same origin.

The hosted static artifact includes the Godot engine license and third-party notices. Game source remains in this repository; the deployment source retains a matching copy and source commit reference. Browser GPU support and physical touch behavior still need target-device testing.
