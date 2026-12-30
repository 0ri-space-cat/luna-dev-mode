# Hybrid 3D UI bridge

hybrid_hud.gd is the scene-facing adapter. The shipped HUD, hacking editor,
remote color editor/spawner, tool art, shaders and font are lifted from the existing
2D Meadows F6 worktree. The copy preserves res:// paths, not a redraw or screenshot.
The original HUD continues to calculate viewport geometry, draw all icons, handle its
radial/circular menu and spell slots, and render the original atlas.

The hybrid world's owner read model supplies authoritative status, mouse/world projection,
entity markers, tool inventory, spell state and callbacks. No 2D world or 2D creature
body is created. The adapter exposes signals tool_selected, spell_selected,
hack_commit, hack_copy, hack_delete, remote_action, compass_changed and hud_action.
The four visible spell positions are kept, with the same enlargement as the 2D branch;
only spell IDs 0/1/2/3/11/12 may be equipped. The set_spell world shortcut replaces
the final slot if a supported spell wasn't already equipped. The original source tool
color/occupancy logic updates the Pokéball icon without synthesizing art.

UI not yet backed by this experiment's world: diary, real inventory items and other
non-requested tools, larger-campaign progression, hidden interface and meta gestures.
The available tool list intentionally contains wand, remote, gravity-gun, compass and
the Pokéball (tamagotchi ID, no care tool). The world must update the read-model
functions and implement signal endpoints. Remote gallery contains only entries provided
by the world, not fake/unimplemented items.

Native UI contract test:
LUNA_QA_CAPTURE_ONLY=1 LUNA_UI_QA_CAPTURE_DIR=/tmp bash tools/qa_cloud_gl.sh /tmp/hybrid-ui.avi res://ui/qa/ui_contract.tscn
(with the usual Godot executable/display environment variables). This tests injected mouse
events through the engine viewport and asserts slot selection, opening the hack editor,
parameter stage/commit, the tool wheel, remote color submit and real spawn request.
It captures the actual Godot frame. The main meadow scene remains independent.
