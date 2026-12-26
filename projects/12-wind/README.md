# 12 · Wind

What hangs between the houses and moves when it blows: eleven pieces of washing, a
flag, a sheet ghost left over from Halloween, wind chimes, a tyre on a rope, and the
yellow ribbons for Elian Vale. Modelled, painted and draped by script; no outside
models or pictures.

```bash
python3 projects/12-wind/textures.py                 # wind.jpg: every piece lying flat, front and back
blender -b --python projects/12-wind/build.py        # wind.blend and wind.glb
projects/12-wind/fetch.sh                            # four CC0 recordings, into assets/cache/wind
python3 -I projects/12-wind/sounds.py                # chimes, chains, a rusty sign, a flag, a shutter, a flagpole
```

- The cloth is cut out flat by the outlines in `textures.py`, pegged to the line and
  left to fall with Blender's cloth solver. What has settled is the model, so the
  creases are where the pegs pull.
- Everything that hangs has its origin where it is tied. Colour red is how much of
  the sky a corner sees, green which part it is, blue how far along a sleeve or how
  loose it is; the second UV of the flag is the flat piece.
- The shaders in `game/scripts/climate/` move them: `washing`, `flag`, `flutter`
  (a loose end), `halyard` (the two ropes of a flagpole), `hung` (what is hard).
  `wind_things.gd` hangs everything up and works out how it swings.
- The recordings are by Joseph Sardin ([BigSoundBank](https://bigsoundbank.com), CC0).
  The flagpole is the one sound made here: a steel tube struck by a snap hook.
