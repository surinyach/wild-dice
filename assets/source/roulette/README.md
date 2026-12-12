# Roulette artwork sources

These transparent PNGs are the editable source artwork. The app uses optimized
WebP derivatives for legacy standalone roulette parts and copies the complete
PNG illustration set into `assets/images/roulette/`: one roulette base, five
independent foliage clusters, a toucan, and a jaguar. The base contains the
stone-and-gold frame, green wheel surface, and center hub; foliage and animals
remain separate layers for animation.

Regenerate the runtime files with Pillow:

```powershell
python assets/source/roulette/build_assets.py
```

## Generation prompt set

- **Base roulette:** complete centered circular temple roulette, warm carved
  stone blocks, gold inlays, engraved geometric marks, turquoise-green inner
  wheel surface and center hub; transparent square canvas outside the circle;
  no foliage, animals, avatars, die, pointer, glow, or text.
- **Disc:** centered circular deep forest-green textured stone interior,
  subtle radial lighting and temple engravings; transparent outside the circle;
  calm center; no sectors, avatars, die, pointer, or frame.
- **Die:** standalone three-dimensional golden rounded cube, beveled edges,
  dark green pips and polished highlights; transparent background; no mount or
  platform.
- **Pointer:** independent downward-pointing beveled gold pointer, symmetrical
  and vertically centered; transparent background; no wheel or text.
- **Foliage clusters:** independent transparent top-left, top-right, lower-left,
  lower-right, and bottom compositions. Use split monstera leaves, broad curved
  leaves, fine fern leaflets, and hanging vines, with distinct silhouettes and
  attachment sides.
- **Toucan:** left-facing head and upper body with a long orange-yellow beak,
  charcoal tip, black feathers, cream face and chest, and a visible eye.
- **Jaguar:** threatening right-facing head, neck, and shoulder with orange
  rosette fur, amber eyes, an open toothed mouth, and no visible legs.

The source illustration files use the `_source` suffix. Run the build step to
copy them into the runtime asset folder without flattening the composition.
