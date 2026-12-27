#!/bin/sh
# Package the two Blood executables with the Linux graphics host.
set -eu
cd "$(dirname "$0")/.."
[ "$(uname -sm)" = 'Linux x86_64' ] || { echo 'Requires Linux x86_64' >&2; exit 2; }
: "${BLOOD_WGPU_DIR:?Set BLOOD_WGPU_DIR to the unpacked wgpu-native v29.0.1.1 directory}"
export BLOOD_WGPU_DIR
test -s "$BLOOD_WGPU_DIR/include/webgpu/wgpu.h"
test -s "$BLOOD_WGPU_DIR/lib/libwgpu_native.so"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
if [ "${1:-}" != "--from-build" ]; then
    cat > "$tmp/cc" <<'CC'
#!/bin/sh
exec clang-19 -DUI_LINUX_HAS_WGPU=1 -I"$BLOOD_WGPU_DIR/include" -L"$BLOOD_WGPU_DIR/lib" -Wl,-rpath,'$ORIGIN/lib' "$@"
CC
    chmod 700 "$tmp/cc"
    export BLOOD_CC="$tmp/cc"
    export LD_LIBRARY_PATH="$BLOOD_WGPU_DIR/lib"
    mkdir -p out
    blood pkg fetch
    blood build -o out/lizard
    blood build lizard.cli.main -o out/gg
fi
mkdir -p "$tmp/dist/lib"
cp -f "$BLOOD_WGPU_DIR/lib/libwgpu_native.so" "$tmp/dist/lib/"
cp -f VERSION out/lizard out/gg assets/bloodline.svg assets/bloodline.desktop "$tmp/dist/"
cp -f ../LICENSE "$tmp/dist/"
ln -s lizard "$tmp/dist/bloodline"
unset LD_LIBRARY_PATH
ldd "$tmp/dist/lizard" | grep -F "libwgpu_native.so => $tmp/dist/lib/libwgpu_native.so" >/dev/null
tar czf out/linux.tar.gz -C "$tmp/dist" lizard bloodline gg lib bloodline.svg bloodline.desktop VERSION LICENSE
echo "$PWD/out/linux.tar.gz"
