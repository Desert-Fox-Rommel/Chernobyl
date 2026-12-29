# Helping out

You don't have to ask first. Pick something from
[good first issue](https://github.com/mitarthpathak/Chernobyl/issues?q=is%3Aissue+is%3Aopen+label%3A%22good+first+issue%22),
say in the issue that you are on it, and send a pull request. For something
big, open an issue before you start, so that nobody does the work twice.

No code? Bug reports, screenshots of ugly corners and
[your frame rate](https://github.com/mitarthpathak/Chernobyl/issues/new?template=speed.yml)
help just as much.

## Set up

You need [Godot 4.7.2](https://godotengine.org/download/archive/4.7.2-stable/)
(the standard one, not .NET), Git and [Git LFS](https://git-lfs.com).
Fork the repository, then:

```bash
git clone https://github.com/YOUR-NAME/Chernobyl.git
cd Chernobyl
git lfs install --local
git lfs pull
godot --headless --path game --import
godot --path game -- --world=town
```

That downloads about 1.7 GB, and the first import takes a while. The downloads
of everybody together come out of one monthly allowance, so please keep your
clone and `git pull` in it instead of cloning again. If `git lfs pull` says
that the quota is exceeded, say so in an issue: it is empty until next month.

Only fixing a text, a script or a document? Then you need no models at all:

```bash
GIT_LFS_SKIP_SMUDGE=1 git clone https://github.com/YOUR-NAME/Chernobyl.git
```

On Windows PowerShell, run `$env:GIT_LFS_SKIP_SMUDGE=1` first and then the
plain `git clone`.

The Blender sources and old screenshots are left out. If you need them:

```bash
git config lfs.fetchexclude ""
git lfs pull
```

## Where things are

| Folder | What |
| --- | --- |
| `game/scripts/life/` | people, talking, cars. What people say is in `game/assets/life/talk.json` |
| `game/scripts/world/` | streets, yards, signs, wet ground, foliage |
| `game/scripts/homes/`, `game/scripts/mill/` | rooms you can enter |
| `game/scripts/climate/` | weather, wind, snow tracks |
| `game/scripts/nature/` | animals, leaves, trees |
| `game/scripts/graphics/` | graphics levels, night light, reflections |
| `game/scripts/feel/` | menus, sounds, camera |
| `game/scripts/*.gd` | the player, the start, the lighting presets |
| `projects/` | Blender scenes and the scripts that build them |

Most of the world is put together in code when the game starts, so the scene
files are nearly empty. [docs/](docs/README.md) has a page for every part.

## Before you send it

The quick check takes seconds and needs no models. It also runs by itself on
every pull request.

```bash
pip install gdtoolkit==4.8.0
python scripts/check.py
```

Then the game's own tests for the part you changed. This lists them:

```bash
scripts/game-selftests.sh --list
```

and this runs two of them (Linux, or WSL on Windows):

```bash
scripts/game-selftests.sh life cars
```

Without WSL, run the command that the list shows, for example
`godot --headless --path game -- --world=town --life-selftest`, and look for
`FAIL`.

And play it. Tests don't see ugly.

## How the code is written

- Tabs in GDScript, types where they fit (`var speed: float`), `snake_case`.
- A comment says why, not what.
- It must still run on Low. If something is expensive, give it a place in
  [graphics_quality.gd](game/scripts/graphics/graphics_quality.gd).
- One thing per pull request. Small ones get merged faster.

## Pictures, models, sounds

- Only what may be shared: made by you, CC0, CC-BY or a similar free licence.
  Files that are "free to use" but not to pass on don't work here, because
  this repository passes them on.
- Every one gets a line in [ASSET_CREDITS.md](docs/ASSET_CREDITS.md): who made
  it, where it is from, which licence.
- GitHub doesn't accept new LFS files from a fork. Attach them to your pull
  request as a .zip, or link to them, and they will be added for you.

## Licence

What you send is published under the [MIT licence](LICENSE), like the rest.
Files by others keep the licence they came with.
