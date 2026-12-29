# Leya — clone recognition, point, and joyful hop

Three new full drawn side-facing animation cels for the author's clone gag.
They are **not** substitutions for the previously accepted 203 locomotion
cells. Existing source banks stay untouched.

- Reference: `../idle-2.webp` (east/profile, exact first registered region)
  and `../idle-0.webp` (south, exact first registered region). Input showed
  the two separately to preserve emerald eye, chestnut hair, elf ear, sage
  dress, crescent pendant, socks and shoes.
- Master (built-in image generation; PNG alpha):
  SHA256 `fa521dee790f99fd7e8d5153aa0e1bfa73903f927e36ee6048c1bd28690eb018`.
- Extracted the three connected character silhouettes, excluding detached
  surprise marks and stray low-alpha pixels. Uniform scale 641/673 from
  original anatomical height, not independent per-frame stretching. Shared
  canvas 680×740, anchor (304, 690); same 0.31677019 world units per source
  pixel as the accepted east idle. Exported lossless WebP.
- `recognize.webp` hands raised, same planted feet;
  `point.webp` index finger toward the actual same-identity actor;
  `hop.webp` joyous airborne pose, shown only during a genuine jump.
  Opposite east/west roles use the same original mirrored alias convention.
- Prompt: identity-preserving exactly three separated full-body cells,
  recognize, point right, joyfully hop with one heel kicked back; preserve
  character colors, anatomical proportions, clothing contours, cel shading,
  scale and side projection; no extra limbs, text, backgrounds or scene.
- Static QA: originals and all three extracted cels viewed at gameplay
  scale, same floor line, natural anatomy, no detached marks. Native
  graphics review remains open; actual runtime selects the registered
  action cels and moves physical bodies through their normal jump physics.
