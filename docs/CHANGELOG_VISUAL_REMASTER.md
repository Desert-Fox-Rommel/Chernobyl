# Visual remaster

At **03:00 Foggy**, step through the gate at 14 Ashgrove and look along
the double yellow line. The fence and the lit side of the house appear
in the wheel tracks. At **10:00 Clear**, the same patches break up into
dry grit. Look back at the porch for the shadow of the branches across
the siding.

[Visual audit](WORLD_AUDIT.md#visual-review-after-bigger-world) ·
[Image sources](ASSET_CREDITS.md#visual-remaster) ·
[Graphics settings](GRAPHICS.md) · [Measurements](#performance) ·
[Checks on a gaming PC](#checks-on-a-gaming-pc)

![Ashgrove before and after at 10 in the morning and 3 at night](visual-remaster/ashgrove.jpg)

The [Bigger World](CHANGELOG_BIGGER_WORLD.md) map, interactions,
animations, controls and sound are unchanged. Each sheet has `aa21e34`
on the left and the remaster on the right. I compared 126 matching pairs
in Godot 4.7.2 at 1280 × 720 on the same machine. The game views use
Compatibility High. The worker study uses neutral studio lighting to
show the fabric and wear. ImageMagick resized and arranged each pair.
The screenshots have no extra lighting or colour correction.

The [image library](../game/assets/finishes/) has **22 original images**
for colour, clouds and water coverage. The [offline tool](../scripts/bake-finishes.gd)
reads these and five existing photographs to derive 24 normal maps and
24 packed surface maps. The standalone house also uses one CC0 panorama.
The panorama is 2048 × 1024. All new game images use Git LFS.

## Outside

* The [sky](../game/scripts/sky.gdshader) lights two original cloud
  images from the current weather. The clouds appear in reflections
  too. [Ground fog and street lighting](GRAPHICS.md#exterior-light)
  leave darker spaces between the pools of sodium light.
* [Paving](../game/scripts/world/wet_paving.gd) uses the grain, worn
  repairs and a water mask at different scales. Lamps catch the damp
  surface. Compatibility High and Ultra trace reflections in the
  deepest patches. Forward+ uses its own screen reflections.
* [Exterior finishes](../game/scripts/world/surface_plates.gd) align
  paint to individual courses of siding, set the mortar below the brick
  and retain each lot’s original colour. Tyres, chipped enamel, bark,
  fallen leaves and the ground all follow the same weather.
* [Contact shading and edge filtering](GRAPHICS.md#contact-shading)
  help a chair meet the floor and keep thin railings continuous. The
  grain is lighter and the HUD stays sharp. Forward+ Ultra calculates
  ambient occlusion and indirect light at full resolution.

![Wet road, shopfront and picket reflections under fog](visual-remaster/rain.jpg)

[14 Ashgrove at 03:00, Compatibility Ultra](visual-remaster/ashgrove-night.jpg) ·
[Market, west approach and mill](visual-remaster/weather.jpg) ·
[Porch, car and autumn ground](visual-remaster/detail.jpg) ·
[Clouds and low sun](visual-remaster/sky.jpg)

## At the front door

In the original build the frosted shade blocked light from the bulb
inside it. Turning on the porch lamp barely changed the coat.
[HouseLights](../game/scripts/house_lights.gd) restores the fixture’s
Blender shadow setting so light reaches the steps. The wall, posts and
worker still cast shadows. The light keeps its position, energy and
schedule.

![Third-person views on the porch and street, walking and running](visual-remaster/player.jpg)

At the edge of the standalone house lot, a band of [distant woodland](ASSET_CREDITS.md#visual-remaster)
now meets the autumn lawn and fades into the approaching fog. The street
scene has its own tree line and leaves that panorama unloaded.

## Inside

[Daylight](TIME_WEATHER.md#indoors-and-outdoors) follows the direction
of each window and the sky’s fade between presets. The seven room probes
capture the rooms without freezing a copy of the player in the glass.
The original house and the nine streamed floors now agree on the scale of
the oak, printed paper and tile. Glazed areas reflect more than grout.

[14 Ashgrove](visual-remaster/house.jpg) ·
[Living room, kitchen and bathroom in three homes](visual-remaster/homes.jpg)

In the [mill](MILL_INTERIOR.md#window-and-lamp-light) the ward and
offices had working lamps but large batches exceeded the local light
budget on Compatibility. Splitting the batches by room brought the
light back to the walls, floor and counters. The main weaving shed
retains its dark aisles and flashlight contrast.

![Receiving, office and ward before and after](visual-remaster/mill.jpg)

In the fixed ward view the share of pixels below 9 on a 0–255
greyscale fell from **77.8% to 7.2%**. In the office close-up it went
from **72.0% to 13.2%**. At most 0.2% of either frame exceeded 235.
Both pairs used 03:00 Foggy and six frames per angle.

## Worker

The [Blender build](../projects/03-character/README.md) separates the
denim trousers from the cotton coat and matches the [game materials](../game/scripts/character_look.gd)
for the knit, flannel, gloves and fasteners. A comparison of the exported
GLBs checked the 65 joints, inverse bind matrices, hierarchy, positions,
UVs, vertex colours, bone indices and weights. They match across all
53,774 body triangles and 1,314 sling triangles. The packed Blender
scene has 28 images and opens offline.

The existing pore and stubble maps now give a broad highlight on the
cheek. The eye still catches a sharper reflection. Both renderers and
the Blender material preview use the same skin tint and normal strength.

![The cap, shoulder and cuffs on the same rig](visual-remaster/worker.jpg)

## Performance

One complete paired run compared `aa21e34` to the visual changes on
`feature/visual-remaster`, before the final startup guard. The game ran
on four CPU cores with 16 GiB RAM. Mesa llvmpipe drew the frames under
Xvfb with Godot 4.7.2, Compatibility High, 10:00 Clear and 960 × 540.
Both launches used empty game data. The operating system and driver
could reuse caches.

| Measure | Before | After |
| --- | ---: | ---: |
| Town ready | 8.97 s | 7.71 s |
| First full view after the fade | 16.19 s | 16.02 s |
| Peak resident memory, GNU time | 3,317 MiB | 3,324 MiB |
| Peak graphics allocation reported by Godot | 819.6 MiB | 804.5 MiB |
| Five views, frames per second | 3.57 | 3.01 |
| Headless ready | 8.08 s | 8.25 s |
| Headless peak resident memory | 1,138 MiB | 1,121 MiB |

The rendered town reached its ready marker 1.26 seconds earlier.
Peak process memory rose by about 7 MiB. On High the software renderer drew
about 16% fewer frames per second. The Low and Medium presets
skip contact shading and the extra wet-road reflection pass. There
was no dedicated GPU. The graphics allocation is the largest of
five readings from Godot, so it does not measure physical VRAM.

The [benchmark](../scripts/benchmark-town.py) rendered 15 warm-up
frames and measured 30 more per camera. The route rate is 150 frames
divided by their combined time. The sample is too small to estimate
run-to-run variance or performance on a gaming PC.

## Verification

* Godot imported the project and exported the Windows **Chernobyl Town**
  release without errors. The exported pack passed the town check
  under Linux Godot with 22 passes and zero engine or script errors.
* Both worlds passed all four quality settings in windowed Compatibility.
  The lighting checks reached all 24 looks in both worlds. The original
  night preset matched all 68 values. The worker suite passed 27 checks.
* Across the nine homes, all 120 [partition checks](GRAPHICS.md#light-across-a-partition)
  passed at eye and ceiling height. On a 0–255 scale the largest mean
  change from the next room was 0.51. The smallest change from the
  lamp in the same room was 19.96.
* The district test passed, including the loading states, 224 camera
  angles and 14 landings. In a separate checkout with the
  [street population and traffic](https://github.com/mitarthpathak/Chernobyl/pull/97),
  the life test exposed a frame when the mill could read an uninitialised
  environment. The startup fix passed that test with zero script errors.
* The new GDScript files passed lint. The project-wide check still
  reports existing style issues. The offline bake reproduced all
  48 normal and packed maps byte for byte.

The original visual changes landed in [PR #98](https://github.com/mitarthpathak/Chernobyl/pull/98).
The paired images, timing run and Windows export isolate the visual
branch. They exclude the separate traffic and population changes.
The final full-suite rerun, repeated benchmark runs and native Windows
playthrough remain unverified. Forward+ ran on the standalone house
and the worker. The software Vulkan house run still reports the
[existing texture warning on shutdown](GRAPHICS.md#room-reflections).

## Repeat the comparison

Use separate checkouts of `aa21e34` and `4318e18`. Run Git LFS pull
and the Godot import in both. From the root of the remaster checkout,
set `base` to the other checkout. The [camera commands](GRAPHICS.md#matched-street-cameras)
use scripts from this branch on both sides.

```bash
base=../Chernobyl-aa21e34
godot --headless --path game --import
scripts/game-selftests.sh --all
python3 scripts/benchmark-town.py --baseline "$base" --fresh --runs 3 --quality high
python3 scripts/benchmark-town.py --baseline "$base" --fresh --runs 3 --quality low
python3 scripts/benchmark-town.py --baseline "$base" --fresh --runs 3 --quality high --preset 0300_foggy
mkdir -p game/build_town
godot --headless --path game --export-release "Chernobyl Town" build_town/Chernobyl.exe
```

## Checks on a gaming PC

* Run the Windows build on a physical GPU. Measure frame times and
  dedicated video memory at the target resolution on High and Ultra.
  The Linux host had no dedicated GPU. The full town used Compatibility
  to stay within the software renderer’s memory budget.
* On Forward+ walk from the mill yard to the receiving bay with the
  flashlight on. Check the volumetric beams through moving doors, then
  aim past a backlit window to inspect hair and glass.
* On the street pan the camera across puddles. Only objects visible in
  the frame can appear in screen reflections. Check how the image
  fades at the screen edge and how quickly the small highlights settle
  while moving.
* In a neighbour’s kitchen, switch the light on and off, walk outside
  and advance the sky through dawn. The partition measurements cover
  direct light at sampled points. Indirect light through doorways and
  the appearance of windows in motion still need a hardware check.
