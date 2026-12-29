# Miya — silent nod, alternating discussion and whisper

Four full drawn side-facing animation cels for the author's clone encounter.
They are additional gestures, not substitutions for the previously accepted
locomotion cells. The 203 original cels and original production assets remain.

- Reference: `../idle-2.webp` exact registered east profile and
  `../idle-0.webp` exact south front. Reference figures cropped separately
  to preserve the established blue-purple braid, curved hair strand, glasses,
  blue eyes, white lab coat, cyan/orange tubes, blue shoes and proportions.
- Master (built-in image generation; PNG alpha): SHA256 `bdd52f1965bd53f843035589f1a7695170e8556d94700ede922c65d61d386132`.
- Extracted four connected character silhouettes, excluding detached low-alpha
  noise. Uniform scale 438/666 from original body height, including hair
  strand; do not normalize the deliberate nod/lean individually. Shared
  384×480 canvas, foot anchor (192,455), original east unit 0.50228311.
  Lossless transparent WebP.
- `nod.webp`: head slightly lowered, lips closed, feet planted;
  `talk_a.webp`: hand raised, mouth open; `talk_b.webp`: alternate lower
  hand, closed lips; `whisper.webp`: hand cupped at mouth, genuine drawn lean
  from hips, planted feet. Existing original east idle doubles as the
  attentive listening pose; there is no invented dialogue text.
- Prompt: exact side identity, full-body four cels for silent nod, two
  complementary discussion gestures and quiet whisper; original clothing,
  anatomy, line weight, palette, feet and glasses preserved, no extra
  figures, text, lines or scenery.
- Static QA: originals and all four extracted cels at gameplay scale, common
  floor line, natural anatomy and pair spacing; actual rendering uses
  opposite horizontal roles and 80 world units at nominal size. Timing
  alternates the actual cels, not programmatically distorted heads/mouths.
  Native graphical playtest remains open.
