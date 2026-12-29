# Toffi — self-hug encounter

Three new full drawn side-facing animation cels for the author's clone gag.
They are **not** substitutions for the previously accepted locomotion cells.
The 203 original cels and original production assets stay untouched.

- Reference: `../idle-0.webp`, exact registered east profile and south
  front of Toffi. Input showed the two separately to preserve emerald eye,
  broad animal muzzle, ivory floppy ears, white trousers with gold stripe,
  orange/yellow jumper and established body proportions.
- Master (built-in image generation; PNG alpha): SHA256 `338d79ac75851fe9a58bb6c75c385ad9a27115ea82d54adee36d980f0616e206`.
- Extracted the three connected character silhouettes, excluding stray
  low-alpha pixels without changing the full drawn character. Uniform scale
  424/701 from original anatomical height, not independent per-frame
  stretching. Shared canvas 432×520, foot anchor (216, 485); same 0.48 world
  units per source pixel as the accepted east idle. Exported lossless WebP.
- `open.webp` open hands and friendly smile, planted feet;
  `hug_high.webp` eyes closed and arm around shoulder/upper back;
  `hug_low.webp` eyes closed and complementary waist-level embrace.
  Opposite east/west roles use the same original mirrored alias convention.
- Prompt: identity-preserving exactly three separated full-body cells in right
  profile, open arms, upper-arm hug, complementary lower-arm hug; preserve
  established palette, body proportions, sweater stripes, animal muzzle,
  green eye and floppy ears; no additional character, legs, text or scene.
- Static QA: originals and all three extracted cels viewed at gameplay
  scale, floor alignment, both possible draw orders, actual gap 54 world
  pixels at nominal size, plus unequal close sizes. Extremely unequal sizes
  need a distinct kneeling/leg-hug pose, not hands floating above a small
  character. Native graphics review remains open; real engine uses ordinary
  collision, normal sprite sampling and actual paired body positions.
