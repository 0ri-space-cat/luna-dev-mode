#!/usr/bin/env bash
# Run a headless Godot test and catch engine errors that don't change exit code.
set -euo pipefail
if [ "$#" -ne 1 ]; then
  echo "Usage: bash ci/run_godot_script.sh res://tests/test_name.gd"
  exit 2
fi
log="$(mktemp)"
trap 'rm -f "$log"' EXIT
# The integrated Administrator regression walks the full forest-valley route
# multiple times and restarts the profile. The public campaign walks from
# the default start to the ordinary credits and the physical White Void route.
# The refuge regression retraces both passages and simulates the NPC schedule.
# Wand magic walks multiple regions and waits for physical and real-time effects.
# Valley route also performs every address-schema migration, the tunnel round trip,
# and a second ecology scene; the 40s budget expired at its final success message.
# Forest Depths walks the ruins, dry valley road and dream in one profile.
# Fairy Realm and Highland now traverse several independent long routes;
# run 1023 reached their 40s limits with no script error reported.
# Forgotten Edge exercises both hosted entries plus multiple portal journeys.
# World alchemy includes a real minute of sampled movement and independent reloads.
# Run 1049 timed out after 22 passing alchemy cases and the wand suite.
# The expanded guardian route also includes two real sleep methods and reloads.
# Raise only the measured long-suite wall-clock limits; assertions and log checks stay intact.
budget=40s
case "$1" in
  res://tests/test_skeleton_valley_route.gd|res://tests/test_skeleton_coast_route.gd|res://tests/test_skeleton_thermal_reactions.gd|res://tests/test_skeleton_alchemy_contacts.gd) budget=60s ;;
  res://tests/test_skeleton_administrator.gd) budget=120s ;;
  res://tests/test_skeleton_city_tools.gd|res://tests/test_skeleton_fairy_realm.gd|res://tests/test_skeleton_highland.gd|res://tests/test_skeleton_secret_finds.gd|res://tests/test_skeleton_natural_alchemy.gd|res://tests/test_skeleton_soot_house.gd) budget=80s ;;
  res://tests/test_skeleton_wand_magic.gd|res://tests/test_skeleton_waterfall_guardian.gd|res://tests/test_skeleton_axolotl_encounter.gd|res://tests/test_skeleton_lullaby_niche.gd) budget=150s ;;
  res://tests/test_skeleton_alchemy_world_contexts.gd) budget=240s ;;
  # Runs 47544617586 and 47545107235 exhausted these wall-clock limits without
  # assertion errors. Run 47539623970 passed in 53s / 29s / 54s respectively.
  # Allow approximately twice the observed successful time; no game-time or
  # assertion changes. Remaining timeouts must still fail and be diagnosed.
  res://tests/test_skeleton_quiet_regions.gd) budget=60s ;;
  res://tests/test_skeleton_proto_refuge.gd|res://tests/test_skeleton_forest_depths.gd) budget=120s ;;
  res://tests/test_skeleton_friend_routes.gd) budget=80s ;;
  # Forgotten Edge passed in 61s and 63s on runs 47542796924/47545107235,
  # but exhausted 80s twice on slower runners without assertion errors.
  res://tests/test_skeleton_forgotten_edge.gd) budget=120s ;;
  res://tests/test_skeleton_meta_first_campaign.gd|res://tests/test_skeleton_luma_city.gd) budget=240s ;;
esac
set +e
timeout "$budget" godot --headless --path . --script "$1" 2>&1 | tee "$log"
godot_status=${PIPESTATUS[0]}
set -e
if [ "$godot_status" -ne 0 ]; then
  echo "::error::Godot test failed or timed out ($godot_status): $1"
  exit "$godot_status"
fi
if grep -E 'SCRIPT ERROR|Parse Error|Failed to load script|Invalid call|Assertion failed' "$log"; then
  echo "::error::Godot script/runtime error in $1"
  exit 1
fi
# Known Godot 4.3 dummy-renderer diagnostic during headless MeshInstance3D
# creation. Report its count but do not hide any unrelated engine error.
if grep '^ERROR:' "$log" | grep -Fv 'ERROR: Parameter "m" is null.'; then
  echo "::error::Unexpected Godot engine ERROR in $1"
  exit 1
fi
ignored="$(grep -c -F 'ERROR: Parameter "m" is null.' "$log" || true)"
if [ "$ignored" -gt 0 ]; then
  echo "::notice::Known headless dummy-renderer mesh diagnostics ($ignored) in $1"
fi
