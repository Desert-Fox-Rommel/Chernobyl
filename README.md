# Chernobyl

a game. it's a town. go walk around.

![Number 14 across the street, in the rain at three in the morning](docs/readme/rain.jpg)

An open-source 3D town for Godot 4.7. People go about their day and talk to
you. Dogs and cats, traffic, rain, storms, and snow that keeps your footprints.
Neighbours' houses and an old mill to go into, with no loading at the door.

| | |
| --- | --- |
| ![Ashgrove by day](docs/readme/day.jpg) | ![Ashgrove in the snow at night](docs/readme/snow.jpg) |
| ![A dog on the street](docs/readme/dog.jpg) | ![Lit pumpkins at a front door](docs/readme/pumpkins.jpg) |

## get it

You need [Godot 4.7.2](https://godotengine.org/download/archive/4.7.2-stable/)
and [Git LFS](https://git-lfs.com). It's about 1.7 GB.

```bash
git clone https://github.com/mitarthpathak/Chernobyl.git
cd Chernobyl
git lfs install --local
git lfs pull
```

## walk the town

```bash
godot --headless --path game --import
godot --path game -- --world=town
```

Start at 14 Ashgrove. Turn right at the gate for the market and the
school. Press **E** at a neighbour's door, a light switch or a marked
object on a hall shelf. Or at a neighbour: they talk. Or at a dog or a cat.

The red car at the gate is yours. **E** gets in, WASD drives, **V** changes
the view. **F5** changes the weather. The first time it opens at three in the
morning, in the rain; after that the hour and the weather are yours.

Old laptop or monster PC, it runs. The built game looks at your graphics
card at the first start and picks one of five levels, from Low to Ultra.
Settings > Graphics has them all, and every part of them by itself.

On Windows, `Update Game.cmd` does all of it: it pulls, gets Godot, builds the
.exe and puts a shortcut on it.

[Walking map](docs/bigger-world/walk.svg) · [Controls](game/README.md) ·
[All the documents](docs/README.md)

## update it

```bash
git pull origin main
git lfs pull
```

then open `game/` in Godot 4.7.2, whatever.

## help build it

Fix a bug, give a neighbour something to say, tell us how fast it runs on your
machine. Start with a
[good first issue](https://github.com/mitarthpathak/Chernobyl/issues?q=is%3Aissue+is%3Aopen+label%3A%22good+first+issue%22).
[CONTRIBUTING.md](CONTRIBUTING.md) says how, and plenty of it needs no 3D files.

If you like the town, a star helps other people find it.

## licence

The code and what was made for this project: [MIT](LICENSE). People, animals,
sounds and materials by others keep their own licences, listed in
[ASSET_CREDITS.md](docs/ASSET_CREDITS.md). Look there before you reuse a model
or a texture somewhere else. Some of them, like the Mixamo animations, may not
be passed on outside a game.

This is a made-up town. It has nothing to do with the real Chernobyl.
