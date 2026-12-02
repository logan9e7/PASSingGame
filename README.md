# Passing Game — Shanti Court

A third-person childhood chase game set in an Indian neighborhood courtyard. Ten selectable original 3D characters, an optional first-person camera, running and **one jump**. The original PASS/acknowledgement rules remain the core game.

[Play the public browser edition](https://passing-game-3d.vangalayadhuvamshisu.chatgpt.site)

## Play

Choose a character and name, select **start as chaser** or **start as runner**, then **Play practice**. Practice includes five roster bots. Tap **Call**, then choose a runner. Only the active target can request a PASS; the named recipient acknowledges before the target changes. Catching the current target first wins. The caught player becomes the next chaser.

- WASD / arrows: run at 7 m/s relative to the camera.
- Space: one jump. Every character has the same reach and collision dimensions.
- Hold right mouse and drag / swipe the right side: look.
- V or **Change view**: switch third/first person.
- Esc: menu / close help or records. Tab: toggle mouse capture.
- Touch: left joystick, right-side camera drag and **JUMP**. Use landscape.

The yellow painted line is the boundary. Crossing it eliminates you even while jumping. Only the active target can be caught, and no area is safe. If the target leaves the round, the chaser calls another. A chaser leaving the boundary/disconnecting stops the round without a catch.

## Roster and arena

Arin, Tara, Kavi, Nila, Dev, Mira, Dhruv, Vamshi, **Sai (female)** and Yash. Original skinned GLB meshes use a common 13-bone rig with Idle, Run and Jump clips; the first modeled pass follows the approved concept identities and colors. Illustrations are art references, not screenshots or identical production models.

Shanti Court has pastel apartments, balconies, a large shade tree, terracotta paths, a dusty play ground, chalk cricket/hopscotch markings, benches, low walls, planters and low stepping blocks. Static geometry is batched by material. There are no slides, duck passages, high jumps, powers or combat.

## In-game presentation

Three top pills show role, live target and **Change view**. **Pause** holds the timer, code, roster and recent events. Call/PASS open an eligible-recipient chooser above Jump; Acknowledge appears only for the pending recipient. The current target retains its marker until acknowledgement succeeds. A red billboard badge with name, ACTIVE TARGET and downward pointer remains visible through courtyard props. Original seeded ground, paving and foliage textures share the existing static batches; a warm sun and shadowless fill light keep Compatibility rendering practical.

## Multiplayer status

**The currently published browser edition supports practice with bots.** This source revision adds a dedicated WebSocket server and browser/native URL join flow; no public server has been deployed. See [dedicated room setup](docs/ONLINE.md). Native builds additionally support private ENet LAN rooms for 4–10 humans: share host IP, UDP port 24567 and the six-character code. All peers must run protocol **4**. The host starts each round. Room codes do not discover or route to hosts.

A hosted public room service, voice input/chat, reconnect, persistent account records, Android APK/AAB releases and physical-phone performance certification are not included in this milestone. Survival records are session-only; avatar selection/name are saved locally on the device.

## Run and verify

Use Godot **4.7.2**. Import `project.godot`, press F5, or:

```sh
godot --path .
godot --path . -- --practice
bash tools/test.sh
```

The checks cover original rules, single-jump/platform physics, removal of old movement actions, all ten model rigs and actual bone animation, both camera states and a real four-process ENet chase through PASS/ACK, catch, scoring and round two. The suite also covers contextual HUD states and six real WebSocket processes (dedicated authority, four players, rejected-code probe). A Compatibility render was reviewed at 1280 × 720. Browser/TLS interoperability and physical-phone touch/performance remain unverified.

See [design lock](docs/DESIGN_LOCK.md), [architecture](docs/ARCHITECTURE.md), [asset provenance](docs/ASSETS.md) and [web export](docs/WEB.md).
