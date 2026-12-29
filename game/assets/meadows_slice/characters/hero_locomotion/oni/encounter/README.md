# Oni — palm-to-palm data exchange and calm discussion

Three new full drawn side-facing animation cels for the author's clone gag.
They are additional gestures, not substitutions for the previously accepted
locomotion cells. Original production assets remain untouched.

- Reference: `../idle.webp` exact registered east profile and south front.
  The two approved atlas crops preserve the distinctive curly cyan/blue hair,
  eyes with star pupils, whale hoodie, shorts and bare feet.
- Master (built-in image generation; PNG alpha): SHA256 `55c8aa23f7a67e48edcbdad2aaa771360d3939fdc79bae5cbcaec1b99ff309af`.
- Extracted the three connected character silhouettes, excluding detached
  low-alpha noise. Uniform scale 702/800 from original anatomical height,
  with the full tuft retained and real planted foot. Shared 440×735 canvas,
  foot anchor (200,703), original east unit 0.2938659. Lossless transparent WebP.
- `palm.webp` upright hand, open and exactly registered in the image;
  contact at (344,229), nominal 42.3167 world units forward of the foot,
  about 139 world units above it. Pair approaches horizontal contact at the
  sum of their actual scaled reach; if the palms are physically different
  heights, the scene waits instead of producing data across empty space.
- `talk_a.webp`, `talk_b.webp` alternate the two calm conversational gestures.
- `palm-eye-mask.webp` is a localized iris interior alpha mask registered to
  the actual palm cel (not a recolored source sprite); source iris retains its
  normal pupil when effect is off. Supersampled mask follows the drawn iris
  contour inside canvas x240–259, y138–173, excluding the sclera and face.
  The runtime shader uses world encounter elapsed time for moving blue
  horizontal strips and a brief green successful-exchange glow. Mirroring
  and native texture sampling preserve registration. No whole-body tint or
  extra audio/text. The shader resets to zero when the encounter ends.
- Prompt: exact side identity, full-body three complementary cels, vertical
  palm directed toward a second clone, two subtle discussion gestures,
  preserve approved hoodie, hair, eye star, proportions and bare feet.
  No added text, props, other actors, backgrounds, motion lines or effects.
- Static QA: original and new cels on one floor line at gameplay scale;
  mirrored palm contact at about 84–86 world pixels, eyes enlarged for exact
  mask registration, blue/green effect composition preview. Actual tests
  confirm palms contact and the material receives the correct mask/mode/time,
  but native graphics output and animation acceptance are still open.
