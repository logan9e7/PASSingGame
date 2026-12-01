# Shanti Court milestone — December 1, 2026

Public browser practice: https://passing-game-3d.vangalayadhuvamshisu.chatgpt.site

Implemented: approved one-arena direction; Indian neighborhood geometry with low jump obstacles; fixed ten-character selection including female Sai; original skinned/animated GLB roster; ordinary jumping only; third-person default and optional first-person camera; chaser/runner practice starts with five bots; original PASS/ACK/catch rules; session survival records; native 4–10-player ENet LAN rooms using protocol 3.

Validation: 85 original rule checks, 37 movement/roster checks, 67 scene/rig/animation/camera checks, practice startup and a real four-process network chase. Scene tests verify all ten models load, all clips exist, run clips actually change bone poses, and camera switches hide/restore the local model. The character authoring pipeline was executed with Blender and a sample model was rendered for inspection.

Web export is built and packaged with matching Godot 4.7.2 templates. Browser GPU rendering, real keyboard/touch play and mobile performance still require target-device testing. Headless success is not a visual or latency certification.

Not a full commercial release: browser online rooms, voice, reconnect, persistent account records and Android package/signing remain. The first modeled characters are simpler than the approved illustrations and may need further art refinement. The older top-down Site is separate.

## Running correction — v0.4.0

The first gait was too upright and small-strided. All characters now run at 7 m/s, with a stronger forward lean, bent elbows, higher knees and faster speed-matched cadence. Trouser stripes follow separate thigh/shin bones. The menu displays v0.4.0 and web game data uses a content-hashed filename to reduce stale caches. These changes address motion; the procedural characters and environment still differ materially from the approved illustrated art direction. They should not be represented as a finished visual match.

Running update validation: 85 original rules, 38 movement checks, 98 scene/pose/camera checks (221 total), plus the four-process ENet round loop. These tests establish motion/state behavior; they do not establish visual fidelity to the approved boards.
