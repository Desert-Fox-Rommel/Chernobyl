# Climate

What falls on the town, how it blows, how cold it is, and how that changes by
itself. [Time of day and weather](TIME_WEATHER.md) is about the light; this is
about everything a light cannot show. [Trees and animals](NATURE.md),
[people and cars](TOWNSFOLK.md) go by it.

![Snow on Ashgrove, with the tracks of a car and of whoever has walked there](../game/screenshots/climate/snow_tracks.png)

## The nine kinds

| | Falls | Wind | What it brings |
| --- | --- | --- | --- |
| Sunny, Normal, Hazy, Foggy | nothing | a light air | the four looks of old |
| Windy | nothing | strong, in gusts | trees bend, leaves run down the street, wires swing |
| Drizzle | a little | light | wet roads, slow drips |
| Rain | steadily | fresh | puddles, rings on them, water off the eaves |
| Storm | in sheets | a gale | lightning over the hills, thunder as late as it is far off |
| Snow | flakes | light | frost; snow that lies, takes tracks and melts |

Left alone the weather turns every two to four minutes into something that can
follow it: fog thins or begins to drizzle, drizzle grows into rain, rain into a
storm, a storm blows itself out. The first change comes 70 seconds into a game.

**F5** is the next kind. The World menu (**F4**) has them all, a box *Changes by
itself*, and a line on how it is outside. Whoever picks a kind keeps it until the
box is ticked again. Both are saved. `-- --climate=storm` starts with one.

![A storm on the market square](../game/screenshots/climate/storm_square.png)

![Whoever has crossed the square since it began to snow](../game/screenshots/climate/snow_square.png)

## What it does

- **Rain** stops at the roofs. A map of the topmost surface over every 40 cm of the
  town tells the drops where to end, so the porch is dry a step behind the edge
  where the gutter runs over. Splashes and rings are where the drops land. At
  night a drop shows where it falls past a lamp, and hardly anywhere else.
- **Streets** are dark and shine after 20 seconds of rain and are dry again two and
  a half minutes after it, with every stain and crack in them. Steps splash on them.
  At night, and on a dull evening as soon as the lamps are lit, every lamp, window and
  headlight draws a long broken streak on them ([more](NIGHT_LIGHT.md)).
- **Snow** lies after a good minute on everything that has no roof, thin at first,
  and on top of whatever lies on the road; it melts in under two, sooner in rain. It
  crunches underfoot.
- **Tracks.** Everything that treads or rolls on lying snow leaves its mark: the
  player's boots, the neighbours' shoes, hooves, paws, the rabbit's four feet at a
  time, tyres, four of them where a car has turned. Snow that goes on falling fills
  them. A trail through a garden means that somebody has been there.
- **Frost** comes without a cloud: on a clear, still night rime grows from about
  eleven until the morning, half as much of it in fog, none in wind, rain or snow.
  Lawns and leaves turn white, and roofs, and the cars that are left out, whose
  windows freeze over in flowers. The roads stay bare. Frozen grass snaps underfoot
  and stays trodden down, dark: whoever crossed a garden in the night can be told in
  the morning by which way they went, and where they stood. From nine the sun takes
  it back, and in the long shadows of the houses it lies until noon.
- **Wind** comes in gusts, and one gust goes through the trees, the grass, the
  leaves in the air, the wires, the rain and the sound of it.
- **What hangs between the houses** swings with it: washing behind 14, 2 and 10
  Garden Lane, a flag on the porch of 16, the porch swing beside it, wind chimes and
  fern baskets on 14's own porch, a tyre on a rope in the garden of 12, the sheet
  ghost, the sign of the bookshop, the ropes of the hospital's flagpole, a shutter on
  number 13 that has lost its catch, and the ribbons round the poles for Elian. In a
  fog there is a chime now and then; in a storm one hears each gust come down the
  street. One can walk through the washing, push the swing and the tyre (**E**), and
  shoot at all of it. Ruth takes her washing in at five and when it rains. The three
  men at number 2 do not, and in the snow theirs freezes stiff.
- **Lightning** is seen first and heard later, at 343 metres a second.
- **Thunder** is minded when it is heard. Everybody looks that way; a clap overhead
  makes people start and say so, sends the dog under the nearest roof, the deer
  into the wood and the pigeons up, and now and then sets off the alarm of a
  parked car.
- **Temperature** follows the hour and the weather. Below nine degrees breath and
  exhausts show. `feels_like()` takes wind and rain off it, and by that the
  neighbours put on caps, scarves and gloves.
- **Breath** comes out of everybody in the cold: the neighbours, the player, the
  dog, the deer. Out of doors only, a street lamp or a torch behind it lights it
  up, and after a run it comes in short puffs.
- **Smoke** stands over the houses in which somebody lives, and tells who is up:
  the oven of the bakery from half past two in the morning, the stoves when people
  rise and when they come home. It bends with the wind; a gale tears it. Nobody
  lives under the other chimneys. The stack of the mill has been cold since 1995,
  though at ten past ten in the evening it is worth another look.
- **People, animals, cars** mind it: umbrellas, doorways, wipers, lamps, longer
  braking distances, a dog that shakes itself ([more](TOWNSFOLK.md)). Snow settles
  on caps and shoulders and melts on hands, laps, shoes and fur.

![Ashgrove on a wet night](../game/screenshots/climate/storm_night.png)

![A pickup coming home through the snow](../game/screenshots/climate/snow_night.png)

![Ten in the morning: rime is left where the houses shade it](../game/screenshots/climate/frost_morning.png)

![The windows of a car that has stood out all night](../game/screenshots/climate/frost_seat.png)

## How it fits together

| Script in `game/scripts/climate/` | What it does |
| --- | --- |
| `climate.gd` | the kinds, how one turns into another, wind, wetness, temperature, keys and menu |
| `climate_looks.gd` | light and sky for the five new kinds at the six hours, made from Sunny and Foggy |
| `sky_heights.gd` | the map of the topmost surfaces: what is under a roof |
| `precipitation.gd` | drops, sheets of rain, splashes, flakes, dripping eaves, the lying snow; all of it moves in shaders |
| `snow_tracks.gd` | the tracks: a map of trodden snow, 2 cm to the pixel (`tracks.gdshaderinc`), which the snow and the grass read; and who has been round the houses on a frosty night |
| `frost.gdshaderinc` | what the sun has thawed already, and what still lies in a shadow |
| `lightning.gd` | the stroke, its light and its thunder |
| `hearths.gd` | the smoke over the chimneys: who has a fire at which hour |
| `breaths.gd` | the breath of the player and of the animals; the neighbours' is in `life/person_body.gd` |
| `wind_things.gd`, `hanging.gd` | washing, a flag, chimes, a swing, a sign, a shutter: hung up, moved and heard |
| `climate_sound.gd` | rain in the open and on the roof, eaves, wind, blowing leaves; duller indoors |

Others ask `Climate.current` (there is none in the house world):

```gdscript
Climate.current.rained_on(at)          # would somebody standing here get wet?
Climate.current.sheltered(at)          # 0 in the open .. 1 indoors
Climate.current.underfoot(at)          # "snow", "frost", "wet" or ""
Climate.current.strength               # the wind now, gusts and all: 1 a still day, 3 a storm
Climate.current.tracks.mark("boot", Vector2(x, z), yaw)
```

Shaders have the same as global values: `climate_wind`, `climate_drift`,
`climate_rain`, `climate_wet`, `climate_snowing`, `climate_snow`, `climate_frost`
and `climate_sun` (the way to the sun, and how far it has thawed what it reaches);
for the night `climate_night_sky` (what a leaf lets through of it) and `climate_edge`
(the `RIM` of whatever a lamp or the moon stands behind).

- **A new kind** is a line in `KINDS` (`climate.gd`): how much falls, how it blows,
  how much colder than the air the ground gets on such a night (`chill`: that is what
  rime needs), how long it lasts and what it can turn into. If its light is new as well, add it
  to `climate_looks.gd`.
- **A new material that gets wet** goes into `WETTABLE` by its name.
- **A see-through card on the ground** (tyre marks, papers, leaves) has to be drawn
  before the snow, or it lies on top of it: `Climate._lay_under_snow()` sees to those in
  the town's `decals_*` and `close_*`; a new one takes `Precipitation.UNDER_SNOW` for
  its `render_priority`. Decals that lie on the ground get wet by themselves.
- **The roads, lawns, leaves, trees and parked cars** have shaders that know how damp
  they are: `WetPaving.moisture()` works it out from the look and counts the rain in,
  and `Climate` has it worked out again while the wet comes or goes. A new one of that
  sort takes its number there, not from `WETTABLE`.
- **Something new that walks** gets a line in `GAITS` (`snow_tracks.gd`).
- **Something new that moves about on the ground**, or lies over it as the snow does,
  goes through `HouseLights.keep_clean()`. The road's patches, cracks, stains and wet
  leaves are decals, and a decal paints whatever stands in its box: shoes, paws, tyres,
  and the snow itself.
- **Something else on a cord or a hook** is a `Hanging`: how long it is, how light, how
  much wind gets there. `WindThings._lift_out()` takes a piece out of the town's own
  models, so that it can move.
- **Whoever ought to mind thunder** joins the group `Climate.MINDS_THUNDER` and has
  a `thunder(metres, from)`.
- The number of drops and flakes goes by the graphics level (`drops`, `flakes` in
  `graphics_quality.gd`).
- The other self-tests and the picture tools get still, dry air, so that they show
  the same thing every time.

The sounds are made by [projects/08-climate](../projects/08-climate/README.md).

## Checks

```bash
scripts/game-selftests.sh climate
```

It turns the clock through a storm, a dry spell, a snowfall and a thaw: every kind
has a look for every hour, the streets go back to exactly what they were, tracks
come and go, rime comes on clear nights only, keeps footprints on the lawn and none
on the road and is gone at noon, there is smoke where somebody has a fire, breath shows out in the cold
and not indoors, the swing hardly stirs in the fog and creaks in a storm, and lightning leaves the light as it found it.
