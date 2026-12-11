# Secondary idle motion · Meadows (F6)

The eight existing unarmed idle cels remain the base. Very small, direction-specific hair/hoodie offsets run through the canonical palette shader only when stationary and grounded. The clock comes from world physics, not shader TIME, so the existing hacking freeze also stops the pose. Feet, scale and actions use their previous code and cels.

South alone has a registered blink. `south_blink.webp` is a lossless 145×280 derivative of the current `../idle/south.webp`; only the visible eye area can differ, inside (60, 69)–(101, 88), exclusive end. The eyelids were registered from the previous approved Luna Idle Visible stand, not its obsolete raised-fist body. Other facings do not use the front eyelids. Do not copy this blink to angled or rear views; add individual eye art if needed.

Regression: `res://tests/test_meadows_luna_idle.gd` runs the actual Meadows interface demo.
