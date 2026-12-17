#!/bin/sh
# Texture import settings for v2 art: mipmaps on for surface textures, off for
# lightmaps; no editor "detect 3D" re-import. Run after godot --import.
cd "$(dirname "$0")/../.."
for f in assets/art2/*/*.png.import; do
  sed -i 's/^mipmaps\/generate=false/mipmaps\/generate=true/; s/^detect_3d\/compress_to=1/detect_3d\/compress_to=0/' "$f"
done
for f in assets/art2/rooms/*.webp.import; do
  [ -f "$f" ] && sed -i 's/^mipmaps\/generate=true/mipmaps\/generate=false/; s/^detect_3d\/compress_to=1/detect_3d\/compress_to=0/' "$f"
done
exit 0
