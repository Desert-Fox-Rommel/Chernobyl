# Which Blender the scripts in this folder use. Sourced, never executed.
# Every value can be overridden from the environment.

# The checksum is the official one published next to the tarball at
# https://download.blender.org/release/Blender5.2/blender-5.2.3.sha256
BLENDER_VERSION="${BLENDER_VERSION:-5.2.3}"
BLENDER_SHA256="${BLENDER_SHA256:-78486c018b4443efe5e75ab54c290ed8c15abafd249b862c2c9ce2530a918eec}"
BLENDER_HOME="${BLENDER_HOME:-/opt/blender-${BLENDER_VERSION}}"
BLENDER_BIN="${BLENDER_BIN:-${BLENDER_HOME}/blender}"
