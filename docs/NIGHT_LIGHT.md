# The town at night

Rain at three in the morning: a grey sky one can make out the roofs against,
warm lamps with dark street between them, wet tarmac that draws them long, and
lit windows that throw their light out on the porch.

![Number 14 in the rain at 03:00, before and after](night/home.jpg)

Everything below is the town's; the house world and the mill keep the light they
had. The day has a few numbers of its own in the same file, for Forward+
([Time of day and weather](TIME_WEATHER.md#the-day-in-forward)), and from Medium on
real water in the street at any hour.
Dusk and dawn go over from day to night by the clock (`LightingPreset.night`, 0 to
1), and neither is darker than the night beside it.

## Where the numbers are

**[`game/presets/night_look.tres`](../game/presets/night_look.tres)** has all of
them, with a sentence to each in
[`night_look.gd`](../game/scripts/graphics/night_look.gd). Open it in the
inspector, change something and save: a game that was started from the editor
shows it within a second. To try a value without touching the file:

```bash
godot --path game -- --world=town --preset=0300_rain --night=sky_fill:4.2,lamp_energy:14
```

What to turn first:

| It should be … | Turn |
| --- | --- |
| lighter or darker as a whole, and still night | `sky_fill` (the light of the clouds on roofs, ground and walls), under a clear sky `sky_fill_clear`, then `exposure` |
| the same on Low and Medium only | `sky_fill_low`, then `exposure_low` |
| lighter or darker at dusk and dawn | `evening_shade`, `evening_sky`, `evening_side`: so many times the night's, at least |
| readable in the corners, without more light in the open | `shadow_fill`, `ground_bounce`, `contact_strength` |
| lighter or darker in the crowns of the trees | `leaves` (how much of the sky one sees through a leaf) |
| more moon | `moon_energy`, and `moon_through` for what each weather lets by |
| more or less of an edge of light round trees, animals and people | `rim` |
| warmer or cooler lamps | `lamp_kelvin` (2800 warm, 3200 cool), `film_kelvin` (what the camera takes for white) |
| larger or smaller pools of light | `lamp_energy`, `lamp_cone`, `lamp_falloff` |
| more light from windows and porches | `window_energy`, `window_reach`, `porch_energy` |
| wetter, or less of a mirror | `puddles`, `film_roughness`, `reflections` |
| more mist round the lamps | `lamp_mist`, `lamp_in_air` |
| thicker or thinner air in the distance | `haze` for each weather; how light it is: `sky_in_air` |
| more or less rain in the light | `rain_in_light`, `rain_in_dark` |
| paler or darker smoke over the chimneys | `smoke_light` |
| clouds one can or cannot make out in fog | `cloud_veil` |
| more contrast | `steepness`: the film curve; it is also what decides how dark the darkest thing looks |

## What gives the light

1. **The sky.** The clouds are drawn with thin and thick places that wander, and
   that picture is a lamp: roofs and ground get more of it than walls, porches
   hardly any. Its strength is set where the engine takes its light from the sky
   (`AT_CUBEMAP_PASS` in `sky.gdshader`), so the sky one sees and the light it
   gives can be set apart. From High on bounced light (SDFGI) carries it further.
2. **The moon** behind it: grey with a little blue, from the south-west, with
   shadows that are hard under a clear sky and wide and soft under cloud. Behind a
   closed lid it is a lighter side to things, not a shadow.
3. **The street lamps** are cones that hang from the arm, 3000 K give or take 200,
   no two quite alike in brightness or colour, with the falloff of a real lamp.
   The nearest ones throw shadows (four on High), as soft as the glass is wide.
4. **Windows and porches.** `window_spill.gd` puts a lamp in front of the nearest
   lit windows and takes it away when the light behind them goes out; the glass of
   the telly flickers on the lawn as well. The lanterns beside the neighbours' front
   doors light their own porches the same way. On Very High the nearest four of them
   throw shadows, on Ultra all of them.
5. **An edge** (`rim`): whoever stands before a lamp or the moon has a thin line of
   its light along shoulders and head; trunks, crowns and animals have it too. There
   is none by day or under a roof.
6. **A last bit from everywhere** (`shadow_fill`), so that nothing is quite black,
   and leaves that let a little of the sky through (`leaves`), so that a crown seen
   from below is a crown and not a hole.

## Wet ground

`paving.gdshader` knows three kinds of wet: the stone that has soaked itself
dark, the film between the stones, and water that stands in the low places
([`road_water.gdshaderinc`](../game/scripts/world/shaders/road_water.gdshaderinc)).
Only the last is a mirror. Rings run over it where drops fall. Trowelled concrete
is finer than tarmac: in the rain its film lies smoother and it soaks darker, so a
sidewalk shines in the lamplight and is still no mirror. Leaves turn brown when they
are soaked, whatever tree they fell from; the carpets under the maples are red in the
sun, and lose most of that under the lamps, where they used to glow like embers.

The town's puddles and potholes are photos and cards. At night a painted sky is a hole
in the light, so they are put away and the street's own water rises in the same places,
by a map of its depth that is made while the game loads
([`standing_water.gd`](../game/scripts/world/standing_water.gd)): with a shore that
wanders between the stones, rings on it, and the lamps and the clouds in it. In Forward+
it is there by day too, whatever the weather: up to three pictures lay over one another
at such a place, and all of them together were a black blot on a sunny road. On OpenGL,
where only one of them is drawn, they stay until it rains. Papers, wrappers and boxes in
the street soak as well.

Lamps that the weather lights on a dark day hardly show on the ground (`lamps_by_day`),
and none of them throws a shadow then.

The long streaks are worked out from where the lamps, windows and headlights
really are (`wet_glints.gd` hands the nearest over, `wet_glints.gdshaderinc` draws
them), because reflections on the screen lose whatever is out of the picture.
They wobble with the water and break where the road is dry. Fences, boards and
sidewalks get their sheen from the weather's list in `climate.gd` (`WETTABLE`), and
people without an umbrella are wet through after a minute: darker cloth, and a shine
on it under the lamps.

## Air

Fog takes its colour from the light in it: from High on it is worked out in
depth, thicker round every lamp (`lamp_air.gd`); on Low and Medium the same
is drawn as a glow. The glow goes over roofs and sky alike. Left to itself the engine puts
all of the lit air before a house and a third of it before the sky, and a roof behind a
lamp stood lighter than the sky over it; at night the sky gets all of it, and
`NightLook.before_the_sky()` has the sky take off beforehand what the air adds without the
lamps. Rain is lit by the lamp it falls past
([`lit_drop.gdshaderinc`](../game/scripts/climate/lit_drop.gdshaderinc)): plain to
see under a lamp, a movement in the dark elsewhere.

## The picture

AgX with its own curve at night, white at 14, bloom only from what is brighter
than 1.25 (the lamp glass, a filament, a headlight), shadows a little cooler and
bright things a little warmer, half of the day's vignette.

What is thinner than a dot of the picture is not lost in the distance: limbs of trees
(`limb_swell` in `detail.gdshaderinc`) and power lines (`wire_solid.gdshader`) are drawn
some two thirds of a dot thick at least. A bare tree is one silhouette against the clouds,
where its sprays of twigs hung in the air, and a line from pole to pole is a line and not
a row of beads.

## On the Compatibility renderer

The same numbers give the same street there; two things are put right for it at the
end of `night_look.gd`. Its shaders take light for a colour as it is shown (sRGB), so
that three times as much sky came out as eleven times and the glow of a drop as
nothing: `told()` says it in its own terms, and whatever gives out light by itself at
night should go through it. And a light that throws shadows is added there to the
finished picture, behind the film, where the same moon makes twice the difference:
`_late()` works out how much of it that takes. Fog in depth, bounced light and
reflections on the screen are not to be had there; the glow round the lamps, the long
streaks and the rings in the puddles are.

## What it costs

| | Low | Medium | High | Very High | Ultra |
| --- | --- | --- | --- | --- | --- |
| Lamps with shadows | 0 | 1 | 4 | 6 | 16 |
| Windows that throw light | 1 | 4 | 8 | 12 | 24 |
| Moon shadows, clear and under cloud | – | 32 / 21 m | 58 / 38 m | 78 / 51 m | 116 / 75 m |
| Fog | by distance, glow round lamps | the same | in depth | in depth | in depth |
| Bounced light, reflections on the screen | – | – | yes | yes | yes |

These are rows of the table of all levels ([GRAPHICS_LEVELS.md](GRAPHICS_LEVELS.md)).

Nothing here adds a pass over the picture. The lamps' cones reach less far than
the balls of light they replace, so fewer things are lit by each. And shadows cost
less than they did: every lamp and every stretch of moonlight draws what throws them
once more, a house with twenty-five materials twenty-five times. Now each house, each
car, each pole and pumpkin, everybody and every animal throws one shadow from one plain
mesh ([`town_shade.gd`](../game/scripts/world/town_shade.gd)), and so do number 14 with
all that is in it ([`house_shade.gd`](../game/scripts/world/house_shade.gd)) and the
litter of a whole square of the town. Under cloud the moon gets by with two pictures of
its shadows instead of four.

There was no graphics card to time it on. Drawn by the processor alone, the shadows of
the lamps and those of the moon were about a fifth of a frame each before they were
thinned out, and the water, the streaks, the rings and the rain could not be told from
the noise. The game's own work besides the drawing is 2.7 ms a frame there (2.3 before
the night and the pets). While the light moves on with the clock or the weather turns it
is 3.4 ms, and was 11: `lighting_presets.gd` used to look through the whole town for the
reflection probes at every step.

If a machine is short of breath at night, turn these first: `lamp_shadows` (in
`graphics_quality.gd`), `moon_shadows`, `lamp_cone` (beyond 78 degrees every degree brings in a great many
things that throw shadows and get no light), then `haze_reach`.

## Pictures from the same places

`game/tools/night_views.gd` stands in ten places, always the same:

```bash
godot --path game --script res://tools/night_views.gd -- --world=town --no-title \
  --out="$PWD/.scratch/night" --weather=rain,storm --hour=3,20
```

`--note` prints how much of each picture is black or burnt out, and its middle.
`--view=name:near@Duchess,2.3,0.8,165:45` stands beside an animal, whoever it is.
Without a graphics card it needs two steps; the head of the file says how.

In the rain at 03:00 on High, before and now:

| | Quite black, before | now | Draw calls with shadows, before | now |
| --- | --- | --- | --- | --- |
| Number 14 | 43.9 % | 0.0 % | 5280 | 3160 |
| The junction | 21.0 % | 0.0 % | 5000 | 3480 |
| Ashgrove Street, east | 27.3 % | 0.0 % | 3290 | 1780 |
| Ashgrove Street, west | 16.6 % | 0.0 % | 4380 | 2900 |
| A neighbour's porch | 63.7 % | 0.6 % | 4740 | 2950 |
| Down the side street | 4.2 % | 0.0 % | 2740 | 1400 |
| Along the kerb | 2.3 % | 0.0 % | 4410 | 3080 |
| Out of the front door | 6.8 % | 1.2 % | 4560 | 2930 |

The same street at five in the afternoon and at six in the morning in the rain, then
at three in a storm, under a clear sky with frost, in fog and in snow:

![Ashgrove Street in six weathers](night/weathers.jpg)

Left as it was, right as it is:

![The junction](night/junction.jpg)

![Ashgrove Street](night/ashgrove.jpg)

![A neighbour's porch](night/porch.jpg)

![Out of the front door](night/front_door.jpg)

![Down the side street](night/side_street.jpg)

![Along the kerb](night/kerb.jpg)
