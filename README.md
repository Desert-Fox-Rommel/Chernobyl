# Chernobyl

![Ashgrove Street in the rain, three in the morning](docs/readme/sunset.jpg)

| | |
| --- | --- |
| ![Ashgrove Street at sunset](docs/readme/rain.jpg) | ![14 Ashgrove at noon](docs/readme/day.jpg) |
| ![Snow in the evening](docs/readme/snow.jpg) | ![Pumpkins in front of a porch at night](docs/readme/pumpkins.jpg) |

## Run the game

**1.** Install [Godot 4.7.2](https://godotengine.org/download/archive/4.7.2-stable/), [Git](https://git-scm.com) and [Git LFS](https://git-lfs.com).

**2.** Download the game (about 1.6 GB):

```bash
git clone https://github.com/mitarthpathak/Chernobyl.git
cd Chernobyl
git lfs install --local
git lfs pull
```

**3.** Import it, once:

```bash
godot --headless --path game --import
```

**4.** Play:

```bash
godot --path game -- --world=town
```

The pictures above are on Ultra. **F1** changes the graphics level.

**On Windows** you can skip steps 3 and 4, and Godot too: double-click `Update Game.cmd`. It gets Godot, builds the game and puts a shortcut on the desktop.
