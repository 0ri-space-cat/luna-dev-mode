# R42 / disabled thrown-field development
Source: original F6 `ecd0804dca77ab19a62f20956402f5c14111374c`,
`game/scripts/skeleton/alchemy_vortex_2d.gd`; recipe and Adventure
dispatch in `consumable_profile_2d.gd` and `start_island.gd`.

This core has **no normal-game caller**, recipe registration, portable state
or input binding. It must not be enabled as a player-facing R42 recipe.
The original thrown dose and drink share the same formula (Cosmo, Geo,
Limbo); 9 seconds default, maximum 18 seconds. The drink requires the real
authored Black Void (zero gravity drift, timed local return, hidden physical
door to Luma city, one-time impostor dialogue). White Void from temporal
Superposition is a distinct realm and is not a substitute.

The field must be initialized only on real dry authored support, inset 14
source pixels, uses a 126-source-pixel attraction radius and 23-pixel
capture radius. Maximum four natural fauna, at same stage/elevation, clear
line and future dry support. Its separate body lease keeps the same RID,
identity, parameters, position, collision and external custody; capture
disables contact and rendering without converting to capsule/portal state.
Native contact friction can cancel F6's ground-plane impulse completely;
the native field compensates the actual body/support material friction
threshold, then applies the converted canonical impulse. It does not edit
mass, damping, friction, position or velocity directly while pulling.
Release waits if the exact original captured location is occupied instead
of teleporting. Timer must receive real simulation delta (STOP = 0).

Before activation:
- Integrate the capture lease into every external ownership/targeting route
  and world-history transaction. Original F6 disallows local-history action
  on a captured body, and serializes the field including remaining seconds,
  center and captured identities. Current 3D world-history schema does
  not yet represent this state; do not save incompatible custody.
- Author and prove the true Black Void/city route; port drink and thrown
  endpoint with dose consumption, validation and historical restoration.
- Prove each world context (phase, wet surfaces, roots, passengers, obstacles,
  release clearance), normal game input and cross-stage/STOP behavior.
- Keep this independent of approved graphics, UI and 2D main/F6 branch.

Other audited blocked F6 recipes:
- R21 SWIM: actual deep water basin bed/mouth and air-shelf geometry,
  controlled Space ascend/Shift descend, timer starts on first physical
  wet contact, expired/CLEAR recovery to reached-side dry anchor. Current
  authored playable wet meadow/lake shelves are shallow decal contact;
  experimental depth art is not approved.
- R40 GRASS_BRIDGE: medium only (not potable); needs authored real break
  between dry bank lips, original creek or Mia's lab.
- R31 ANIMATE_COMPANION and R32 ANIMATE_UMBRELLA: named in original
  Adventure profile, absent from actual original F6 implemented recipe
  map. Require approved inanimate prop entities, temporary living-state
  custody, companion pursuit/shove or hostile umbrella shove, exact
  restoration; current tools/food are not substitute NPCs.

## Native proof result (not approved for merge)
Candidate e9addb4c39d5b4c5c560719f637a5bc0082a1c73 tree
0977c7d5a30ba56aefb6ff2d173372a5d0fa17bb. Native visual run
53213605068 reached a genuine contact-solver stall in all four 30/60
direct/shell cases. Fox begins at (1.44375,-0.023,-0.369815) and
moves approximately .316-.319 metres. It then stops around x=1.125,
before entering the 23-source-pixel capture radius. The test did not
reach capture/release/capacity assertions; these remain unverified.

Diagnostic run 53214249215 (native 30Hz direct) demonstrates that the
body remains eligible, ground and projected forward ground ray legal,
wall segment clear, and only collision contact is `MeadowWalkableFloor`.
Across ticks 30 through 210 body position stays exactly
(1.130118,-0.021384,-0.370948), despite the field applying a native
horizontal velocity (-0.50504,0,0.001481). This points to an internal
triangulated floor contact/solver obstruction rather than a recipe
timer, wall path or actual water boundary; no terrain or body transform
was changed to bypass it.

The ground disc + purple arcs were visually reviewed in actual native
shell gameplay. No player-facing trigger exists. Resolve the real floor
seam/rigid-body slide issue independently, then re-run all native
capture, exact clearance/release, capacity and historical tests before
any activation. Preserve source/route prerequisites above.
