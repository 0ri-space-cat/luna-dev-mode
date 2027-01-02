# Private Luna body-control foundation (not enabled in shipping game)

Source: original F6 `ecd0804dca77ab19a62f20956402f5c14111374c`.
Meadows authority: `game/scripts/meadows/meadow_duplication_lake.gd`
177–206, 654–698, 240–260 and `game/tests/test_meadows_duplication_lake.gd`
49–55, 144–190, 239–270. Shared input comes from `entity_fixture.gd:
apply_player_input()`, and Meadows `stroll_interface.gd` distributes the
same movement and a single jump edge to eligible physical bodies.
Adventure camera focus is a distinct implementation; do not substitute
camera FOLLOW selection for actual Meadows control.

## Original behavior
- First physical Lake copy autonomous, control source NONE. Ordinary
  developer living-body editor sets autonomy false + CONTROL_SOURCE PLAYER.
  Later copies inherit deliberately controlled source status, not inventory
  contents, unique tokens, scripted state or attachments.
- E switches to the nearby pre-authorized body, targeted if pointed. Other
  controlled bodies release control; clones return to autonomy. Shift+E
  retains all previously controlled real bodies; same region and distance
  guards. Home recovers original without moving it.
- Active body is actual actor/caster/observer. Before changing body the old
  hand must leave the genuine retained wand on valid dry support; no
  teleportation or replication. Inventory is one shared set. Cancel
  pointer/windup, reset actor-relative portal/history traces, update
  observer and camera. Body's ID, model, position and physics stay real.
- All controlled bodies receive same movement/jump; attachment state and
  gravity/time grouping remain physical. Nearby controlled group crosses
  valid gate with actual attached cargo: no partial travel or fake carrier.
- Portable/profile uses selected identity + all independent control rows;
  rewind preserves canonical original and selected binding, no duplicate
  body, no RID in disk state.

## This branch's actual private foundation
- `luna_control_registry_3d.gd`: immutable original body reference,
  clone ID lookup checks actual registry/parent, separate logical control
  membership from active actor. Pure selection preflight produces the
  planned control states and wand-drop requirement; it deliberately does
  **not** mutate actor/camera or inventory. Validates identity-keyed
  logical snapshot schema but does not integrate into disk/history.
- Real `LunaClone` CharacterBody3D retains existing independent collider,
  rig, size, palette, native portal/ground/wet/knockdown route. Adds
  dormant CONTROL_SOURCE and actual shared-input movement, jump edge,
  sprint easing, native friction/portal inertia and skeletal run/jump
  pose. Its ordinary autonomous path is unchanged by default.
- Shared input sample comes from real existing world input tick before
  actor-local root/knockdown gate (global modal/absence/phantom guards);
  existing Lake tick supplies it only when foundation deliberately
  installed. No normal scene initializes foundation, no player-facing
  editor/camera/selection route, no profile or main-branch change.

## Required atomic vertical slice before activation
1. Canonical original versus active body binding. Primary original is
   currently a plain CharacterBody3D whose movement fields (collider,
   model, size, spring, gait, magnetic/window slide, portal momentum,
   eye/rig leases, pose, jump, region) live on Meadow. Clones have their
   own advance path. Convert/encapsulate per-body state and route active
   gameplay through selected binding while canonical LUNA remains
   original. Avoid double stepping active clone or aliasing logical ID.
2. Actual tool lease: `artifact_custody_3d.gd:floor_anchor/commit_ground`
   validates and drops real retained wand at old body's dry support;
   `playtest_mechanics:_retire_held/_ensure_held` parks and re-equips same
   mesh, but must bind active rig. Rebuild self-hack skin envelopes on
   active rig, release old gesture, revalidate all actor-bound tool,
   alchemy/closed eyes, portal/door, camera, pocket, ride and hand-carry
   handles. Reject invalid switch without any partial mutation. F6
   allows only valid nearby eligible targets and no attached switch;
   preserve UI gesture priority, E/Shift+E/Home and target selection.
3. Portal `step_player/player_transit` is active singleton,
   `step_clone/other_routes` passive bodies. Route by actual identity,
   preserve passive original and active clone, actor-specific crossing
   and group-gate clearance with attached cargo. Current `lake.travel`
   resets only world.player; needs group placement plan before mutation.
4. Save/rewind: current `world_history_3d.gd` serializes literal LUNA
   from world.player and clone rows independently; strict
   `profile_clone_state_3d.gd` rows contain 26 fields, layer4/mask15, no
   control source. `world_restore_3d.gd`, `temporal_clones_3d.gd` and
   shell profile checkpoint must serialize canonical original and active
   ID separately, add control fields with legacy defaults (original
   PLAYER, clones NONE), validate registry and selected body, preserve
   rollback and witnesses. Never serialize active clone as original or
   duplicate rows. Until atomic implementation, foundation must never
   be installed in normal gameplay or used with profile/rewind.
5. Controlled copy inheritance, active body-specific life/recovery and
   all native E/Shift+E/Home, shared 3-body input/jump, real wand drop/
   pickup, group gate, portal, profile save/restore and rewind proofs
   direct/shell 30/60 before any product activation.

### Additional exact body-state distinction
Original F6 Meadows `stroll_interface.gd:3889` exposes
`[actor.get_parameter("health"), mana, stamina]`: body-specific health
with shared Mana/Stamina. Current native clone has no independent life
or health record. The selected-body binding must preserve original life,
clone life, recovery and health mutation, not give one global health
pool to distinct bodies. Clone-specific held-eyes state and self-hack
skin bound cache must follow the actual physical model.

## Verified private foundation results
Code candidate d79b8f6b9bc875ebe9124b44575806c233617e31, tree
c480d4c2d2a7abdfd95c8dd06a4d603a35de87a0. Exact native 30/60 both
direct and actual shell proof ab2cc57c6a83cf9bffb3a78dcd3c236f09a73e58,
run 53221625480, four successful jobs:
- 60 Hz: actual held D movement in metres original/clone1/clone2
  [0.804189682, 0.804189682, 0.804147720]; actual Space vertical rise
  all three 0.491998702 m.
- 30 Hz: actual held D movement [0.825544357, 0.825544357, 0.825567245];
  actual Space vertical rise all three 0.533665270 m.
- All three bodies came from ordinary native Lake water birth route,
  remained distinct actual CharacterBody3D collision/model identities,
  jumped and landed; revoking one clone leaves its actual body stationary,
  STOP prevents passive controlled actor movement. Default shipping
  scene had no installed foundation. Invalid control assignment,
  forged control snapshot and read-only solo/dual preflight validated.
- Direct and shell measurements identical at each rate; no script or
  shader errors. These are native headless physical gameplay tests,
  not proof of actual selected actor switch, tool drop, profile or
  group gate. Those are explicitly not implemented.

- Native graphical actual 30 shell proof
  7a5e8292ed71e72302ac970ead2e6a6685fbd028 run 53221673972 success,
  artifact 18434082254. Three actual full-size shell screenshots reviewed:
  distinct Lunas at Lake shore, synchronized native walking and jump,
  unchanged approved art and separate silhouettes.
- Dormant default regression proof 9285edc3073e5199f4b7ddf1d30e5604bf4462e0,
  run 53221915881, all four 30/60 direct/shell jobs successful. Each
  executed actual portable Lake clone profile, interrupted portal clone
  profile (provenance/serial/forged-checksum fallback), actual actor
  portal local/ratio/cross-screen/clearance, immutable portal history
  topology/cross-region/rollback/transit guard. No script errors.
  This confirms default behavior remains intact while foundation is
  disabled, not that control states can yet be persisted.

## Dormant body-local state extraction (verified: e957d2125ebc23d1e2bb746aa90cd3642a9f1954, run 53226518624 all native 30 shell/60 direct and each three profile/portal checks success)

The original scene still owns its canonical CharacterBody3D, model and
collider. It now registers a `LunaBodyRuntime3D` with weak native
identity references, and each actual copy owns a separate instance.
Body-local walking gait, sprint/air, size spring, floor-history markers,
slide leases, speed/gravity, and life values use the same backing type.
The established Meadow and Playtest field names remain compatibility
accessors to the **canonical** state. Clone movement accessors point to
their own state. The original and clones retain distinct physical nodes,
real motion and approved art; there is no control activation, no profile
schema change, and no selected-actor reassignment in this milestone.

The shared control native check now also verifies distinct runtime
instances and model/collider ownership, canonical life API and distinct
life/speed fields, and separate physical window-slide leases. This is
structural groundwork, not a claim that clone damage/respawn, self-hack,
tool transfer, group crossing or active-selected save/rewind exists.

## M2 private local actual selection transaction (not shippable)

Only the isolated native QA explicitly sets `selection_enabled` on an
otherwise uninstalled control registry. Existing normal scenes still
never instantiate it. This stage routes the actual selection to the
native actor/rig/capsule/body-state input and life path, while the
canonical original remains its own independent physical body and moves
with passive real input only if it still has control membership. The
old hand uses the physical custody floor-anchor and retained-item release
transaction before selected identity is rebound. Self-hack mesh bounds
are rebuilt on the actual new rig. Local Home returns canonical identity,
not position. The original Lake copy source remains canonical even
when a copy is selected; private deliberate clone control/life
inheritance is initialized on the new actual copy.

This milestone intentionally has no player-facing activation, group
gate crossing or active-selected save/history. The private local
selection demonstration requires same-region targets and no open
portal routes; the old single-body gate reset is not invoked during it.
These are private safety fences pending the full native group/portal
and immutable profile/rewind ownership contract, not final game rules.
Default scene behavior remains unchanged. M2 verified exact source 5f4a31e9040a1666f30598275885e2e4ffa51ad3 on published portal 14d7, tree ec8f5c9b5f9fc037b13bdf503d40308f5711f4a2, all four graphical direct/actual WINDOWED shell 30/60 runs 53230419387 success; actual pointed farther clone chosen, retained wand same physical RID/model, solo and dual actual movement and jump, Home canonical. Rebased 60 shell normal profile and both published portal E/door suites run 53230096131 successful. The actual shell test maps virtual game coordinates through its live outer frame rather than sending a viewport-local coordinate to the outer desktop.

## M3 private real group/portal routes (native selected/passive portal preflight PASS 53231188287; group preflight passed blocked+open gate and requires real F6 pickable authorization in carry fixture; final proof pending, no shipping activation)

The private registry now routes actual selected clone transfers through its
native actor portal solver while a passive canonical original has a
separate actual body-local route, collision and size commit using the
same portal pair. A local selected actor can recover canonical identity
across authored regions through Home, without replacing/moving that body.
Portal E priority and threshold hints from the published source remain
unchanged for ordinary gameplay.

The private authored Lake group gate plans real destination support and
capsule clearance for the active physical root and attached cargo before
committing anything. F6 follow_nearby enumerates hero rows, but Travel.physical_root
explicitly requires accepts_player_input and a grounded physical root.
Nearby authorized grounded companions may follow as whole groups;
autonomous, distant or blocked companions stay on their source side.
Actual attached source clearance to the gate and destination group
clearance are both checked. The same actual hand-carried/mounted native RigidBody and hero
remain attached across a checked gate; no inventory or fauna replica.
This uses a dedicated attached solver relocation receipt, not a portal
hide/respawn or a generic pending relocation that would detach it.

The private selection still is not initialized by normal scenes.
Active-body profile/rewind, screen/desktop identity and developer
authorization remain separate required milestones; this is not yet a
complete or player-enabled feature. No new areas or art.

## Private M4: canonical identity in portable and immutable history

The authored original `LUNA` is never serialized through the currently selected actor alias. Its native capsule, rig, health, pose and region are explicit; the independent body-control extension contains only logical IDs/membership/life/sprint/air/epoch and each authored region. Portable profiles do not contain native RIDs, and private imports require an already-authorized source registry plus fresh isolated staging. Historical membership changes are separately witnessed against actual native instances and immutable core rows; selected pose binds the actual selected clone when recorded. A forged raw membership, dead selected/controller row or foreign identity is rejected before mutation. Existing default profiles without this extension still use the authored original, and ordinary native clone rows continue their prior contract. This milestone is not shipped. Individual active personal-status leases and deleted-selected-body historical pose reallocation are not yet authorized; full editor, real status/AI law, game-window handling and combined regression remain future private work. Camera rift custody and immutable/disk witnesses are retained exactly in the combined base.

## Private M5a: independent personal leases and actual potion collision

Native `hero_state_for`, logical hero identities and per-body pace now keep Eterna/Pyro/Tempo/size/Energy/Lumo/Hydro/Chill/Stone/Angel effects with their own real body when the observer switches. The passive original and copies retain real movement clock, health/size springs and own visible art (burn, wet, glow, stone, halo), including actual thrown dose and puddle contacts. Original collision layer 2 is included only by the private hero-specific potion ray/sphere sweep; no physical layer is changed to make picking work. Stable `@LUNA` denotes the canonical body, and `@<clone-id>` denotes that body: temporary status and spill hit arrays are independently validated/staged/rewound. During fresh import the base core applies only already allocated targets, then the separate genuine clone staging materializes and validates every remaining target and status, using actual new rig/RIDs. No live control enabled. Flight, ice/stasis, ghost, sink, magnet, electric and other unresolved active-only ownership are still explicitly refused during a private selection while those effects are active; full multi-body adapters and editor/desktop interactions remain future work.

## M6 — Private native autonomous retirement / immutable reallocation

F6 `meadow_duplication_lake.gd::_depart_clone`: unobserved autonomous exits retire the exact departing copy only after a supported physical destination is found; observed arrivals survive as real bodies. The private 3D gate uses the existing dry arrival/capsule transaction, no replacement stand-in. Blocked destination leaves source identity intact. Selection/history authenticate the immutable selected-pose source against the independent clone-history native instance receipt and authored rig; a legitimate historical resurrection rebinds only the mutable restore plan to the newly allocated native rig/collider/RID, preserves the archived row, and refuses applying to a wrong active body if control binding fails. Fault rollback retains prior absent/present identity and branch. No shipping activation.

## M7 — Private actual native developer editor

The F6 `AI_ENABLED` and `CONTROL_SOURCE` fields remain independent on an actual non-active clone. Only a genuine developer-wand local body lease may commit control-source changes. The selected self editor, distinct passive canonical editor, remote HACK projectile and reflection use the exact stable logical body ID plus native instance, not the current `LUNA` alias. Physical fields apply only to that native state. Hidden projectiles never expose mind parameters. The approved whole-model RGB-registration wrapper receives an exact temporary visual receipt tied to the same body, model and wrapper, without loosening rigid native identity. The actual held wand drop/recovery preserves its model/RID. Core report and visual feedback reflect actual selected identity. The completed private QA uses native E, real click/select/Save, self hold, cursor discovery, physical wand slot, native HACK collision/reflection, and Home. Canonical autonomous AI, active-only physical leases, full shell/desktop custody, and final product activation remain excluded until independently implemented and proven.

## M8 — Private explicit native shell/desktop custody

The same selected native CharacterBody and collider hold ownership even while its one actual articulated model temporarily lives in the authorized shell runtime desktop stage or the authorized creature foreground viewport. Both receipts bind the exact body, model, stage, owner and shell host; no arbitrary foreign parent is accepted. `active_luna_state()` never silently aliases the canonical original on temporary presentation displacement. Passive canonical cursor carry reserves the actual native source body, restores the exact original model and validated native dry landing, forbids Alpha insertion, and resumes body-local simulation after release. Active selected clone receives actual frame editor/cursor authorization; its same model and RID move onto the fictional desktop, enter/animate the original 2D Alpha actor through the designed handoff, reverse back and return to the exact selected native body via real input, with independent canonical/clone state preserved. Default original frame route remains unchanged. This is still private until the remaining body-local effect/autonomy and deployment integration are sealed.
