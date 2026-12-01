# Architecture

`RoundRules` is the rendering-independent authoritative simulation. It owns eligibility, input speed, one jump, gravity/platform support, target selection, pending PASS, acknowledgement, catch precedence, boundary elimination, survival and next-chaser state. Small bounded substeps prevent skipping props or catches. Rendered and physical obstacle boxes share one catalog. Catches require overlapping body heights and unobstructed contact; jumping does not grant immunity.

`Session` hosts native ENet LAN games and practice bots. Input is finite, normalized, sequence-checked, rate-limited and expires after 350 ms. Clients never submit positions, catches or scores. Critical phase/target/PASS transitions are reliable; ordinary compressed snapshots are sent at 20 Hz. Snapshot sequences reject stale packets. Protocol 3 removes legacy movement and admits up to ten players. This is player-host authority, not trusted dedicated hosting.

Avatar selection is a sanitized index into a fixed ten-character catalog. Every model uses a common 13-bone rig, three clips and identical physics. The display proxy interpolates authoritative positions and plays Idle/Run/Jump. Model changes replace only visual state. Local ConfigFile preferences retain name/selection; survival records remain session-only.

`arena.gd` builds original neighborhood geometry and batches static meshes by material. Its physical props also obstruct the third-person camera. `main.gd` controls camera-relative input and local first/third person. `game_hud.gd` owns roster selection/preview, contextual call/PASS/ACK controls and shared help/records modal. There is one Jump button and no legacy movement shortcuts.

The web export is single-thread Compatibility. Browser ENet actions are hidden and rejected; it runs practice. Public browser multiplayer, microphone speech/voice, reconnection, identity and durable records require additional implementation. No external credentials or analytics are shipped.
