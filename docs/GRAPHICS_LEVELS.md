# The five graphics levels

| Level | For | Drawn by | In short |
| --- | --- | --- | --- |
| **Low** | An old laptop, a PC without a graphics card of its own, 4 GB of memory | OpenGL | The whole town, drawn as simply as it goes |
| **Medium** | Built-in graphics of the last years, small graphics cards | Vulkan | Shadows of the nearest lamp, the film, more grass and rain |
| **High** | A graphics card | Vulkan | Light that bounces, air with depth, reflections of the scene itself |
| **Very High** | A strong graphics card | Vulkan | More shadows, finer light, everything from further off |
| **Ultra** | The strongest graphics cards | Vulkan | Everything the engine and the town have, at its most |

![The junction at three in the morning, in the rain, on all five levels](graphics/levels_night.jpg)

![Number 14 on a clear day](graphics/levels_day.jpg)

## The first start

Nobody has to know what their PC can do. The first time the game looks at the name of the graphics card, at the
memory and at the number of processors, and picks a level
([graphics_start.gd](../game/scripts/graphics/graphics_start.gd), `CARDS`).

1. Low is drawn by the simpler of the engine's two renderers, OpenGL. The engine settles on a renderer when it
   starts, so for Low the game starts itself once more, before anything is loaded.
2. With OpenGL the driver builds a shader when something first needs it, and the picture stands still for as long.
   So behind the loading screen a camera [goes once round the town](../game/scripts/graphics/first_walk.gd), by night
   and by day, in rain and in snow, at a tenth of the size. What was built is kept on disk. It takes a minute at
   most, Space skips it, and what is left is seen to at the next start.
3. The level is tried out where the title shows the street. While a picture takes longer than 36 ms the level goes
   down. On Low and Medium the picture then gets fewer lines where it is still slow, or more where there is time to
   spare.

All of that happens once. The title says what was found ("Graphics: Low, found for this PC"). A level the player
chooses stays, however slow it is. Another graphics card in the PC, and the game looks again. It does so as well after
an update from the version with four levels: the Ultra of that time asked for less than High does now, so a level chosen
then says nothing about these. The day build starts on Low, as before, or on the level it was left with if the graphics
card is good for that, and tries it out in the same way.

## Settings > Graphics

![The graphics page, on the build machine, which has no graphics card](graphics/page.jpg)

- **The five levels**, with a line on what each is for.
- **Seven parts**, each with a level of its own: textures, shadows, light with reflections and fog, smooth edges,
  distance and detail, grass with leaves and rain, camera effects. An old card with much memory can have the
  textures of Ultra with the shadows of Low.
- **Resolution scale**, from 25 % to 200 % of the window. Without a word from the player the level decides.
- **FPS limit**: as the screen has it, 60, 30, or none.
- **Renderer**: by the level, or always one of the two. "Restart now" takes it over at once.
- **Find the best for this PC** does the first start's search once more.

F1 goes through the levels while playing. F4 and F10 have them too.

## What a level has

All of it is one table, [graphics_quality.gd](../game/scripts/graphics/graphics_quality.gd): a row for each thing, a
value for each level, and a second row with `_gl` at the end where OpenGL differs. Nothing in the town asks which
level is on. It asks for a row: `GraphicsQuality.value("lamp_shadows")`. The most telling ones:

| | Low | Medium | High | Very High | Ultra |
| --- | --- | --- | --- | --- | --- |
| Lines of the picture | 540 | 720 | all | all | all |
| Widest picture on a surface | 512 | 1024 | as made | as made | as made |
| Sun's shadows reach | 32 m | 60 m | 110 m | 150 m | 220 m |
| Shadow map of the sun | 1024 | 2048 | 4096 | 8192 | 8192, 32 bits |
| Edge of the sun's shadows | sharp | sharp, smoothed | softer the further off, 24 samples | the same | the same, 32 samples |
| Street lamps with shadows | 0 | 1 | 4 | 6 | 16 |
| Headlights and torches with shadows | 0 | 0 | 0 | 2 | 6 |
| Lit rooms seen from the street | glow only | glow only | 80 m | 120 m | 200 m |
| Windows and doors that light the ground | 1 | 4 | 8 | 12 | 24 |
| Of them with shadows | 0 | 0 | 0 | 4 | all |
| Light that bounces (SDFGI) | – | – | 16 rays | 32 rays | 128 rays, new in every frame |
| Fog with depth | – | – | 96³ | 128³ | 192³ |
| Reflections of the scene | – | – | 64 steps | 160 steps | 512 steps |
| Smoothed edges | none | TAA | TAA, 2× MSAA | TAA, 4× MSAA | TAA, 8× MSAA |
| Simpler shapes far off | 5 pixels wrong | 2.5 | 1 | 0.5 | never |
| Things are seen from | half as far | ¾ | as given | 1.5 × | 2.5 × |
| Houses and cars as one piece | from 30 m | from 50 m | never | never | never |
| People and animals | to 45 m | 55 m | 70 m | 110 m | 170 m |
| Triangles of grass | 23,000 | 140,000 | 320,000 | 860,000 | 2,700,000 |
| The thick grass round you | 4 m, thin | 4 m, half | 4 m | 5 m | 7 m, twice as thick, and grass up to 38 m |
| Drops of rain | 1,100 | 3,000 | 5,200 | 7,000 | 12,000 |

`-- --graphics=lamp_shadows:9,lines:400` tries single rows out, `-- --quality=ultra` a level, both for one run only.

## Low

What makes it light, and where:

- **Memory.** Pictures wider than 512 pixels are read from disk in one of their smaller copies
  ([texture_diet.gd](../game/scripts/graphics/texture_diet.gd)): 275 MB instead of 950. The whole town, loaded, takes
  1.3 GB, those pictures and all shapes included. Going up a level brings the large ones back while the game runs.
- **Pieces.** From 30 m on a house or a car is one simple mesh with the colours of its materials
  ([plain_far.gd](../game/scripts/graphics/plain_far.gd)), and small things go at 36 times their own length
  ([view_distance.gd](../game/scripts/graphics/view_distance.gd)). The junction by night takes 670 draw calls, not
  2,630; the hall of number 14, 1,090 instead of 4,950.
- **Lamps.** None throws a shadow. Rooms are lit up to 10 m, street lamps burn up to 30 m, and further off their
  glow stands for them. OpenGL gives a thing no more lamps than `limits/opengl/max_lights_per_object` in
  `project.godot` says, those nearest to its middle. The roads are one piece half the town long and need up to 43;
  with twelve their ends stayed dark.
- **Processor.** People and animals that are not in the picture move in every fifth frame.
- **No waiting.** Walking about the town used to build some 530 shaders one by one. After the first walk 29 are left.

On the software renderer of the build machine a picture of the junction in the rain takes 270 ms, down from 610.

## Ultra

Every row of the table is at its most there, and a test keeps it so. On top of High that means above all:

- every street lamp in sight throws shadows, and so do headlights and torches;
- lamps in rooms burn, seen from across the street, up to 200 m off, and two dozen windows and doors light the ground,
  with the shadows of rails, pickets, leaves and whoever goes by in that light;
- light bounces with 128 rays for each probe, in every frame, over six cascades; the shade in corners is worked out
  for every pixel;
- shapes never get simpler, whole trees stand up to 200 m off, and lawns are thick with grass from fence to fence;
- the sun's shadows go on to 220 m, the moon's to twice the night's own setting.

There is room above it: *Resolution scale* goes to 200 %. The rooms' own reflections (1024 pixels) come with the
next start, as the engine sets them up once.

The table's shadow maps, fog and edges take about 3 GB of the graphics card's memory at 2560 × 1440 (High: 1.1 GB, Medium
0.2 GB, Low 0.1 GB), and the town another 1.2 GB. With less than 6 GB start with Very High.

## Medium, High and Very High

The town's days were made on Low and its nights on High, and by day High was the duller of the two. There the sun and
the shade have a strength of their own now ([The day in Forward+](TIME_WEATHER.md#the-day-in-forward)). By day too there
is water in the street that shows the sky and the houses, a low sun throws the long shadows it ought to, and in the
rooms the light from the windows comes back from the floor to the ceiling.

## When it does not come up

- `Chernobyl.exe --rendering-method gl_compatibility -- --quality=low` starts the lightest version there is.
- The game writes down which renderer to begin with only after the town has been on the screen for a few seconds.
  Should it ever fail with that one later, delete `renderer.cfg` (the day build: `renderer_day.cfg`) in
  `%APPDATA%\Godot\app_userdata\House Interior Test`. `settings.cfg` beside it holds the level; without it the game
  starts as if for the first time.

## Tests

`-- --world=town --levels-selftest` goes through the table, the first start with simulated PCs, the page, the first
walk, and the town from Low to High and back. `scripts/game-selftests.sh levels` runs it.
