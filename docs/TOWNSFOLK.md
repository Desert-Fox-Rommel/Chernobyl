# People and traffic

Chernobyl has neighbours: twenty-three people in the streets and three behind
the wheel. The code is in `game/scripts/life/`; the models come from
[projects/06-townsfolk](../projects/06-townsfolk/README.md),
[projects/07-traffic](../projects/07-traffic/README.md) and, for what people
carry, [projects/11-street-things](../projects/11-street-things/README.md).

![Earl and Andre at the fire in the garage court](../game/screenshots/life/fire_night.png)

![Lloyd Kessler waiting for the number four](../game/screenshots/life/bus_stop_night.png)

![Ruth and Carol on the corner of Mill Road, Marcus coming up the pavement](../game/screenshots/life/corner_day.png)

![Walter Hale, Lloyd Kessler and Peter Lang on a snowy morning](../game/screenshots/life/bus_stop_snow.png)

| File | What it does |
| --- | --- |
| `town_cast.gd` | Who lives here and what a day of theirs looks like (`PEOPLE`), what stands about because of them (`THINGS`) |
| `townsfolk.gd` | Keeps their clock, answers what they ask of the town, tells them about shots and guns |
| `townsperson.gd` | One person: where they go, what they do there, the weather, fright |
| `person_body.gd` | The body: clips, what the hands hold, eyes, lids, jaw, breath, winter things |
| `talk.gd` | What is said, and what they have been told; the lines are in `assets/life/talk.json` |
| `things.gd`, `drum_fire.gd` | Cups, umbrellas, a rake, a suitcase; the drum with the fire |
| `home_windows.gd`, `window_*.gdshader` | Who is at home, seen from the street: lamps, shadows on the curtains, the television |
| `walk_map.gd` | Where feet can go: a quarter-metre map made from the town's collision |
| `usable.gd` | What E works on: people, the dog, cats |
| `street_traffic.gd` | The route, the right of way, who drives, what is parked (`CARS`, `PARKED`) |
| `street_car.gd` | One car: paint, plates, driver, wheels, lamps, signals, wipers, spray, sounds |
| `my_car.gd` | The player's own: getting in, four tyres on the road, the view from the seat |
| `school_bus.gd`, `line_four.gd` | The bus before the school; the last bus from the mill |
| `car_looks.gd`, `car_*.gdshader`, `rider.gdshader` | Paint, liveries, lamps, wet glass, passengers |
| `life_test.gd`, `cars_test.gd` | The self-tests |

`town.gd` calls `Townsfolk.come_out()` once, after the world pass.

## Who is out, and when

| Who | By day | By night |
| --- | --- | --- |
| Walter Hale | walks past number 14, reads faces from a bench on the square | cannot sleep: to the bus stop and back |
| Danny Pruitt | the corner of Mill Road, from noon | the same corner |
| Lloyd Kessler | a bench on the square, with the Courier | the bus stop, with a suitcase |
| Marcus Bell | coffee on the square | walks Ashgrove with a torch |
| Officer Novak | the square, now and then | outside number 16; tries the door of number 12 |
| Beth and Peter Lang | sweep and rake the yard of number 16 | |
| Ruth Amsel, Carol Dunn | talk on the corner of Mill Road | |
| Lou Marchetti | the junction box on Mill Road | again from half past six |
| Erin | up and down Ashgrove | the pay phone at the station |
| Tony Russo | his car, which will not start | the same |
| Grace Adeyemi | the hospital, the pavement, the market | |
| Nora Whitcomb | writes the empty houses down, takes pictures | |
| Sam Ortega | runs, seven to eleven | |
| Diane and Ray Kemper | talk on the square | |
| Frank Doyle | the square, with a clipboard | the square, with a cigarette |
| Dot Marsh | the bakery, from two in the morning | |
| Earl Tibbs, Andre Baptiste | the repair bay, the square | the fire in the garage court |
| Hank Lowery | | the fence on Garden Lane |
| Gus Petrov | the allotments | |

Somebody whose hours end walks home, and is gone once nobody is looking.

## What they do

- **They talk.** `E` in front of somebody: they stop, turn and say who they are;
  the next time what they make of the night or the weather, and a little more of
  their story. `E` again goes on, walking away ends it. Four pairs can be
  overheard from about eight metres.
- **They want to know things.** The hint changes when the player has found
  something out: the grey cat, the stray dog, the foreman's log, the horn. What
  they are told changes what they say, and for Carol where she goes.
- **Weather.** Umbrellas go up in the rain. Who has none goes under the nearest
  roof, unless they do not mind; then their clothes soak dark and shine under the
  lamps, and take five minutes to dry. Below eight degrees hands go into pockets and
  breath shows. They look up at thunder, and start when it is right overhead.
- **Winter things.** When it feels colder than about eight degrees, wind and wet
  counted in, whoever comes out has a cap, a scarf or gloves on, each their own:
  Walter's flat cap and striped scarf, Grace's bobble hat, Diane's plum set. On a
  mild afternoon they leave them at home. Nobody changes while somebody looks.
  Lying snow stays on caps and shoulders, not on hands, laps and shoes.
- **Manners.** They wait at the kerb for a car, keep to the right, walk round
  one that has stopped across their way, and step round a player who stands
  there after a moment. Under a roof each has a dry spot of their own.
- **A gun** held up to somebody puts their hands up. At a shot within 45 m some
  run and the others get down; it passes. Officer Novak comes to his feet, and
  Lloyd does not look round. Shots pass through people: nobody can be hurt.
- **Ten past ten at night**, when the clock runs, the mill's shift horn sounds
  twice. There has been no steam for three years. Everybody stops and looks.

## At home

![Ray Kemper at his window at 10 Garden Lane, two televisions, the kitchen](../game/screenshots/life/windows_night.png)

Five houses are lived in: 16 and 15 Ashgrove, 2, 6 and 10 Garden Lane. Who is not
out is in there, and it shows in the windows (`HomeWindows.HOUSES`).

- **In the evening** a lamp burns where somebody is. They go from room to room;
  the lamp they leave goes out behind them, sooner or later. Upstairs they are
  seen: a shadow on the curtain, larger and softer the nearer they are to the
  lamp, somebody busy, somebody who stands at the gap between the curtains and
  looks out. A television flickers.
- **At bedtime** one lamp goes out after the other. All night there is light in
  the kitchen and one bedroom of number 16, in the kitchen of 10 Garden Lane, and
  in Erin's at number 15, in case her sister comes back. Gus Petrov falls asleep
  in front of the television; in the lane one can hear it.
- **In the night** somebody gets up now and then. A shot, a horn or thunder wakes
  them: a light, somebody at the window, dark again.
- **A torch** held at whoever stands there makes them step back. For a while
  nobody shows.
- **Downstairs** the rooms are real. Their lamps go with the windows until the
  player has been at the switch. From further off a card behind the curtains
  stands for the room; so it is upstairs, where nobody can go.
- **Nobody lives at number 13.** Between ten and five, when the player is in the
  street and not too near, a small light sometimes goes along behind its upper
  windows. It is gone when one comes close, or shines a torch at it.

The curtains, nets and blinds are those `house_fronts.gd` hangs by day. In these
houses they get a shader that lets the lamp through: how much light arrives where,
whose shadow is in it, and the far wall of the room as a ray through the window
would meet it, so that it moves as one walks past. That is two hundredths of a
millisecond a house, and no lamp more for the renderer.

## Adding somebody

1. A line in `projects/06-townsfolk/cast.json`, then the three commands in its
   README.
2. A line in `TownCast.PEOPLE`: where they are from which hour on. The comment
   at the top explains every word.
3. A block in `assets/life/talk.json`: `first`, `night`, `day`, `story`, `bye`
   and the greetings; `|` splits a line into two breaths.
4. `scripts/game-selftests.sh life`: it takes everybody round the clock and says
   which place has no room and which way cannot be walked.

After moving a wall, a fence or a house, make the walk map again:

```bash
godot --headless --path game --script res://tools/bake_walk_map.gd -- --world=town --no-title --no-life
```

## Cars

The fallen tree closes Ashgrove to the east and cones close Mill Road, so all
traffic drives one round: School Street, Ashgrove, nose into Mill Road, back out,
west past the square, Orchard Road, Garden Lane. It passes number 14's corner
twice each time. Three cars drive by day and two at night.

![Paul's pickup on Orchard Road, past the market square](../game/screenshots/life/pickup_day.png)

![The sedan on Ashgrove at three in the morning](../game/screenshots/life/sedan_night.png)

- Drivers signal, slow for bends, stop at the end of School Street, and take
  turns past the car abandoned on Ashgrove and in the mouth of Mill Road: who
  sets out first has the narrow stretch until they are through.
- They brake for the player, for people and for each other, and honk at anyone
  who stays in the road. In rain and snow they go slower and need more room.
- Lamps come on from 17:30 to 7:00 and in haze, fog, rain and snow. Wipers go as
  fast as it rains, wheels throw spray, exhausts smoke in the cold.

### Standing about

| Where | What |
| --- | --- |
| Before number 14 | the player's own red hatchback |
| Before number 16 | Officer Novak's police car; at night its lights turn while they are on duty |
| Mill Road, by the junction box | Lou Marchetti's van from the electric company |
| At the pumps | Tony Russo's sedan, with its hazard lamps on |
| Before the garages | the tow truck of Orchard Motor |
| By the market | the van of the bakery |
| Garden Lane | Hank's pickup, a blue hatchback |
| By the school | a wagon, and school bus number 12 with its door open |

![The police car before number 16 at three in the morning](../game/screenshots/life/police_night.png)

### The player's own car

![The red hatchback at the gate of number 14, Nora Whitcomb writing the houses down](../game/screenshots/life/my_car.png)

It stands at the gate of number 14. `E` gets in. It has stood out in the damp
and does not start the first time. After a [frosty night](CLIMATE.md#what-it-does)
there is nothing to be seen through its windows; once the engine runs the heater
clears the windscreen in a quarter of a minute, from two holes above the dash
upwards, and the other windows after it.

| Key | Gamepad | |
| --- | --- | --- |
| `W` `S` | triggers | gas; brake, then backwards |
| `A` `D` | left stick | the wheel; the indicators follow it |
| `Space` | | handbrake |
| `H` | | horn; people get out of the way |
| `L` | | lamps |
| `V` | | from the seat, or from behind |
| `E` | | get out |

![At the wheel in the rain](../game/screenshots/life/wheel_rain.png)

It goes where the front wheels point as long as the road holds. From 20 mph it
stands after about 5 metres on a dry road, 8 in a storm and 20 in snow. Walls,
trees and other cars stop it, kerbs lift it, and whoever drives it brakes for
people: nobody can be run over. From the seat the rain runs down the glass until
the wiper takes it, the roof drums, and the hands go round with the wheel. The
other drivers wait behind it, and the neighbours walk round it wherever it is left.

### School bus number 12

![School bus number 12 before the school, its door open](../game/screenshots/life/school_bus.png)

One can go in and sit out the rain. At night, somebody who walks through to the
back hears children, a long way off. It stops at once.

### The last bus

The number four from the mill has not run since 31 October 1995. Between 21:00
and 5:00, to somebody who has been out on Ashgrove or Mill Road for a while, it
comes up the hill through the fog, all its lamps on and every seat taken. Nobody
drives it. The passengers turn their heads. It goes west and the fog closes
behind it. Some of the neighbours have something to say about it afterwards.

It stops for whoever stands in its way, and opens its door.

![4 MILL ROAD](../game/screenshots/life/last_bus.png)

It does not come back for 8 to 15 minutes. "The last bus comes" in Dev Mode
(`F10`) calls it at any hour, and "To your own car" puts the player beside theirs.

### Adding a car

A line in `StreetTraffic.CARS` for one that drives or in `PARKED` for one that
stands (kind, paint, plate, place and heading), then
`scripts/game-selftests.sh life cars`. The kinds are `sedan`, `wagon`, `pickup`,
`hatch`, `van`, `tow`, `cruiser` and `bus`. After parking one, the neighbours
walk round it without a new walk map.

## Checking

```bash
scripts/game-selftests.sh life cars
godot --path game --script res://tools/people_views.gd -- --world=town --no-title --out=/tmp --shot=lloyd:rain:3:lloyd:0:30:3.2:1.1:46
godot --path game --script res://tools/life_studio.gd -- --out=/tmp --people=ruth:talk:1.5 --close
godot --path game --script res://tools/car_views.gd -- --world=town --no-title --out=/tmp --shot=bus:foggy:3:four@75:1.9,1.25,8.6:5.2,1.2,19:60
godot --path game --script res://tools/car_views.gd -- --world=town --no-title --out=/tmp --shot=ruth:clear:20:window@house_L13,17.75,4.38,-34.43,ruth,look,5:14.6,1.6,-27.5:17.6,4.1,-34.4:26
```

`life` tries every place, seat and way against the town's collision,
drives the route, runs ten minutes of traffic and two and a half of everybody's
day, talks, sits down and gets up, points a gun, fires a shot, goes through the
hours, lets it rain, and looks at the windows of the houses. `cars` drives the player's car: over a kerb, into walls,
at people, in dry, wet and snow; gets in and out in awkward places; walks through
the school bus; and follows the last bus through the town to see that it touches
nothing.

Other self-tests run without people and cars, because they walk fixed lines
through the streets. `--no-life` does the same for a normal run.
