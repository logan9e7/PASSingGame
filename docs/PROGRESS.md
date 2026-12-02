# Milestone status — December 2, 2026

Version 0.5.0 refines the existing Shanti Court vertical slice. All ten rigged roster models, their Idle/Run/Jump clips, the two camera modes, single-jump physics and original chase/PASS/catch rules are preserved.

Implemented in this revision:

- Three top pills: compact role, centered live target, Change view. Timer, room code, roster and recent events live in Pause.
- Billboarded red name / ACTIVE TARGET badge with downward pointer, visible through props. Badge layers clear together on elimination/end and hide for the local first-person camera.
- Contextual Call/PASS/Acknowledge near the right thumb. Call/PASS open a two-column eligible-recipient chooser; ten-player layout stays above Jump. Repeated snapshots preserve an open chooser, while role/eligibility changes clear stale choices.
- Touch camera swipes run after GUI handling. Joystick/look fingers release even over buttons; pause/help clear held movement.
- Warm courtyard sun and shadowless bounce fill, softer shadow settings, original seeded dust/paving/foliage textures, shared materials and existing static batching.
- Protocol 4 dedicated WebSocket authority, browser/native ws/wss URL joining, retained native ENet, admission-only snapshots and owner handoff. See [server instructions](ONLINE.md).

Validation with Godot 4.7.2:

| Check | Result |
| --- | --- |
| Import / GDScript parsing | Passed |
| Original round rules | 85 assertions passed |
| Single-jump / obstacle movement | 38 assertions passed |
| Ten character rigs, real bone animation and cameras | 98 assertions passed |
| Contextual HUD, 10-player chooser, modal/input cleanup, target badge | 32 assertions passed |
| Native practice startup | Passed |
| Four real ENet processes: avatar, jump, PASS/ACK, movement catch, scores, round two | Passed |
| Dedicated WebSocket authority + four real clients + wrong-code probe | Passed, including jump/catch/round two and owner handoff |
| Real Compatibility render, Mesa software GPU at 1280 × 720 | Reviewed HUD and chooser screenshots; no engine errors |
| Web resource pack | Exported; this is a PCK, not a complete browser export |

The renderer warned that software-driver VSync changes are unsupported. Render captures are diagnostic artifacts, not evidence of phone frame rate.

Not deployed by this revision: the public browser site or any online server. The workspace has no matching Web export templates, so a new complete HTML/JS/WASM browser export is not claimed. Browser/TLS interoperability, physical Android touch/safe areas, sustained GPU/thermal performance, multi-room discovery, reconnection, accounts/voice/persistence and Android APK/AAB remain outstanding. The dedicated implementation is one room per process and needs a reachable TLS proxy for HTTPS browser clients.

Run `bash tools/test.sh` for the automated suite. `tests/visual_capture.gd` can produce deterministic render captures when run with a real display/Compatibility renderer. Undo this revision by reverting its commit; save preferences and simulation rules were not migrated.
