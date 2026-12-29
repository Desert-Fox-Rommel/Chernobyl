# Working with Blender

The scenes were made with Blender 5.2 LTS. `scripts/install-blender.sh` installs that version on Linux
(checksum-verified); `scripts/env.sh` is the one place where the version is written down.

A scene that a script can build is built without a window:

```bash
blender -b --python projects/00-hello/build.py
```

Rendering works the same way. Save the .blend first: what is on disk is rendered.

```bash
blender -b projects/x/x.blend -o //renders/frame_#### -f 1             # one frame
blender -b projects/x/x.blend -o //renders/frame_#### -s 1 -e 120 -a   # animation
```

## In scripts

- To start from an empty file use `bpy.ops.wm.read_homefile(use_empty=True)`. `read_factory_settings()`
  unloads every addon as well.
- After loading a file (`read_homefile`, `open_mainfile`) `bpy.context` has no window, and most operators
  fail. Run what follows inside
  `with bpy.context.temp_override(window=bpy.context.window_manager.windows[0]):`, as
  `projects/00-hello/build.py` does.
- Without a graphics card use Cycles on the processor with denoising on. Work at low samples and a low
  resolution, and raise them for finals.

## Where things go

```
projects/<nn-name>/
    build.py            script(s) that build the scene
    <name>.blend        the saved scene
    renders/            finished images and animations
    assets/             files only this project uses
assets/cache/           source files that can be downloaded again (not committed)
.scratch/               throwaway captures and test renders (not committed)
```

- Keep the script that builds a scene next to its .blend.
- Save with `bpy.ops.wm.save_as_mainfile(filepath=..., compress=True, relative_remap=True)`.
- A .blend must stand on its own: run `bpy.ops.file.pack_all()` before the final save.
- .blend, image, .glb, .fbx and video files are stored in Git LFS (`.gitattributes`). A new clone needs
  `git lfs install --local` once. Every changed version is stored in full, so keep textures as files beside
  the .blend while a scene is in progress, and pack them at the end.
- Keep HDRIs at 2k (4k at most).
