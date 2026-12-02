# Dedicated WebSocket rooms

Protocol 4 adds a native, headless Godot authority reachable by browser and native clients. ENet LAN rooms and offline practice remain available. No external service or credentials are required to run the server locally. This is a single-room dedicated-server implementation, not a deployed public relay or Nakama integration.

Run with Godot 4.7.2 and this repository:

```sh
godot --headless --path . -- --server --port=24568 --code=PLAY42
```

Alternatively set `PORT` and `ROOM_CODE` in the process environment and use `--server`. A six-character code is required. The server bootstrap skips arena, character models and HUD instantiation. The authority has peer ID 1 and consumes no player slot. The first admitted client owns Start/Next round; ownership passes to another admitted client when that owner leaves. Chaser-disconnect rules remain unchanged. When everyone leaves, the process returns to an empty lobby.

To test locally, run four native clients, enter `ws://127.0.0.1:24568` and `PLAY42`, then have the owner start. For clients on another device, replace localhost with the server's reachable address. To use a browser build from HTTPS, place the server behind a TLS reverse proxy with WebSocket upgrades enabled and join using `wss://your-host/`. The current public practice site is unchanged by this source update.

The server validates admission, protocol, actions and input using the same rules as LAN. Unregistered peers get no state snapshots and have ten seconds to complete admission. Clients send inputs and actions, never positions/catches/scores. WebSocket input and compressed 20 Hz snapshots use reliable channel 0; native LAN retains its ordered UDP snapshots and reliable critical transitions. Protocol 3 clients cannot join protocol 4 rooms.

Run `python3 tools/websocket_test.py` for a real dedicated process, four clients and a rejected-code probe. It covers registration, snapshot privacy, PASS/ACK, replicated jump, movement catch, round two and owner handoff. This local test does not establish browser/TLS interoperability, internet latency or sustained phone performance. TLS hosting, room discovery, reconnection, authentication, persistence and deployment remain separate work. Room codes are admission checks, not accounts or a public directory.

## Render deployment

The public shared room runs in My Workspace on a free Singapore web service. The gateway endpoint is `wss://passing-game-room.onrender.com/room`; readiness is `https://passing-game-room.onrender.com/health`. The browser build pre-fills the shared room endpoint/code. This is a public demonstration room, not an authenticated private group.

Render uses `python3 server/build.py` and `python3 -u server/run.py`. The build pins the official Godot 4.7.2 archive and SHA-256, then copies only Session, RoundRules and the avatar catalog into a minimal project. No rendered models/HUD are loaded by the server. Python's standard-library gateway exposes HTTP readiness and forwards WebSocket handshakes/frames unchanged to Godot on an internal port. The parent forwards shutdown and exits if Godot fails. Configure `ROOM_CODE` in Render; do not put credentials in source.

Free instances sleep when idle; the first connection may require about a minute and a retry. Use four distinct player names to start a round. New rounds remain controlled by the first admitted player, with handoff after departure. Live state and records are ephemeral across restarts.
