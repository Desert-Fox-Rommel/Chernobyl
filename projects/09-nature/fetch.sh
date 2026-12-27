#!/usr/bin/env bash
# Get what the animals are made from, into assets/cache/animals (not committed).
#
#   projects/09-nature/fetch.sh
#
# Models: people's own work on Sketchfab, shared under CC-BY 4.0, from the copy
# in the Objaverse set. Who made which is in game/assets/animals/CREDITS.md.
# Sounds: BigSoundBank (Joseph Sardin, CC0) and the sound library of
# Yellowstone National Park (National Park Service, public domain).
set -euo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
to="${ANIMALS:-$here/../../assets/cache/animals}"
mkdir -p "$to/sounds"

get() {   # file, address
  [ -s "$1" ] && return
  curl -fsSL --retry 3 -o "$1.part" "$2"
  mv "$1.part" "$1"
  echo "  $(basename "$1")"
}

models=https://huggingface.co/datasets/allenai/objaverse/resolve/main/glbs
while read -r name path; do
  get "$to/$name.glb" "$models/$path.glb"
done <<'LIST'
deer        000-010/7d988ce63dae499297bc2c46007240f0
dog         000-042/56de4df672654ed599777d2980bf0f53
cat         000-047/7239efeec7104dc3af46a8842a66aec0
rabbit      000-081/073eef14ae3c4d06808498c3ba895e67
squirrel    000-109/adc573b9e44448448f63eacd0dbdbd7f
screech_owl 000-056/1b34de1b8208495abb37b4b629c1f8a3
barn_owl    000-081/19c989a6681145bc999c332699eb852e
crow        000-111/45a169ef98804f06a9b7a4af1a04d6f9
sparrow     000-003/fc347fa4d3b84a3c99df887a36c4e2fe
pigeon      000-005/fbd238669a074875bd1709cf60de25e9
dog_terrier         000-012/54e67354447b41caa943c7ebd66b9732
dog_retriever       000-095/6ff3ec85501e444db8d0161c0dcfaedb
dog_hound           000-116/a89b49b3d9c647a8805d8d5287f47f48
dog_york            000-134/cd236d93f16346c580bbf9f0b03d0e14
dog_dachshund       000-117/046f4d21810e4bf68feabe393a6b83cf
dog_dobermann       000-091/9c066ff5286e4daea0d40e5a3f1141ec
cat_tuxedo          000-053/28d33c1592e14d8b895d36a1e0dfaa5d
cat_kitten          000-137/4ae3704cd65b423ab994545988d4db1a
cat_asleep_tabby    000-127/188c5a603ca64993b89bdc57ae0e047d
cat_asleep_white    000-025/eceaf20563ce4ab1908119a04a79f3be
dog_asleep_brown    000-062/0de99fd62dc643a484352f5031060582
dog_asleep_shepherd 000-075/faa9f521b7eb4e02b2bd6701a42318d9
LIST

for id in 0436 0476 0916 1400 1403 1890 1891 1892 2352 2954 3461 3462 3463 3464; do
  get "$to/sounds/bsb_$id.ogg" "https://bigsoundbank.com/UPLOAD/ogg/$id.ogg"
done

park=https://www.nps.gov/nps-audiovideo/legacy/mp3/imr/avElement
while read -r name file; do
  get "$to/sounds/nps_$name.mp3" "$park/$file"
done <<'LIST'
goose       yell-YELLCAGE20160914T04ms.mp3
coyote1     yell-Coyotes.mp3
coyote2     yell-YELLCoyotes150315.mp3
raven       yell-RavenBlackSandBasin.mp3
redsquirrel yell-YELLSGYredsquirrel2004320.mp3
redfox      yell-YELLMJ23200837redfox.mp3
LIST
