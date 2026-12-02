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
