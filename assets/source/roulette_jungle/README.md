# Roulette jungle decorations

The `*_source.png` files are separate transparent artwork cutouts used by the roulette decoration layer:

- `toucan_source.png` and `jaguar_source.png` are the side characters.
- `foliage_broad_source.png` and `foliage_vine_source.png` are reusable foliage clusters.

To regenerate the runtime PNGs, run from the repository root:

```powershell
powershell -ExecutionPolicy Bypass -File assets/source/roulette_jungle/build_assets.ps1
```

The script scales each image to a maximum dimension of 1024 pixels and writes it to `assets/images/roulette_jungle/` with alpha transparency preserved.
