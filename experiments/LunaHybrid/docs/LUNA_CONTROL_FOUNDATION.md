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
