#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
export SDL_VIDEODRIVER=offscreen MESA_GL_VERSION_OVERRIDE=2.1
dir=$(mktemp -d)
trap 'rm -rf "$dir"' EXIT
for mode in base no-light no-shadow no-texture play sequence; do
    YALEO_TEST=$mode YALEO_CAPTURE="$dir/$mode.ppm" timeout 20 sh yaleo
    test -s "$dir/$mode.ppm"
    if [ "$mode" != base ] && cmp -s "$dir/base.ppm" "$dir/$mode.ppm"; then
        echo "Missing visual change: $mode" >&2
        exit 1
    fi
done
YALEO_TEST=base YALEO_CAPTURE="$dir/src.ppm" timeout 20 sh yaleo --source
cmp "$dir/base.ppm" "$dir/src.ppm"
echo 'Yaleo GL OK'
