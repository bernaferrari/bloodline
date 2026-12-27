#!/bin/sh
# Experimental cross-build. Native Windows CI remains the release gate.
# Requires the llvm-mingw UCRT distribution and an LLVM clang matching
# Blood's emitted IR. Nothing in this script is shipped with the app.
set -eu
cd "$(dirname "$0")/.."
: "${LLVM_MINGW:?Set LLVM_MINGW to the unpacked LLVM-MinGW directory}"
cc="$LLVM_MINGW/bin/x86_64-w64-mingw32-clang"
ircc=${BLOOD_IR_CLANG:-clang}
test -x "$cc"
test -f out/icon-tools/node_modules/resedit/package.json || {
    echo 'Install resedit@1.7.2 into out/icon-tools before packaging.' >&2
    exit 2
}
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/headers" "$tmp/native" out
# MinGW exposes a one-argument macro for WIDL aggregate returns. Preserve
# Blood's explicit return buffer and the original SDK header on disk.
sed -E 's/^#define ID3D12DescriptorHeap_(Get(CPU|GPU)DescriptorHandleForHeapStart)\(This\) .*/#define ID3D12DescriptorHeap_\1(This,handle) ((This)->lpVtbl->\1((This),(handle)))/' \
    "$LLVM_MINGW/x86_64-w64-mingw32/include/d3d12.h" >"$tmp/headers/d3d12.h"
blood pkg fetch
for name in lizard gg; do
    entry=lizard.main
    if [ "$name" = gg ]; then entry=lizard.cli.main; fi
    blood build "$entry" --target x86_64-pc-windows-msvc --emit ir -o "$tmp/$name"
    (
        cd "$tmp/$name"
        awk '/^native-src: / {print $2, $NF}' MANIFEST.txt >sources
        if [ "$name" = lizard ]; then
            while read -r c digest; do
                "$cc" -c -O1 -std=c23 -ffunction-sections -march=x86-64-v3 -I"$tmp/headers" \
                    -D_WIN32_WINNT=0x0A00 -DWINVER=0x0A00 -DNTDDI_VERSION=0x0A00000C \
                    -DWIN32_LEAN_AND_MEAN -DNOMINMAX -DUNICODE -D_UNICODE -DCOBJMACROS \
                    "$c" -o "$tmp/native/$(basename "$c").o"
            done <sources
        else
            cmp sources "$tmp/lizard/sources"
        fi
        # Target the GNU Windows ABI for stack probes and UCRT startup.
        mkdir objects
        find . -name '*.ll' -print0 | xargs -0 -P "${BLOOD_LINK_JOBS:-2}" -I % \
            "$ircc" --target=x86_64-w64-windows-gnu -O1 -march=x86-64-v3 -ffp-contract=off \
            -Wno-override-module -ffunction-sections -fdata-sections -c % -o objects/%.o
        "$cc" -s -o "$tmp/$name.exe" -Wl,--stack,8388608 -Wl,--gc-sections -Wl,--no-insert-timestamp \
            objects/*.o "$tmp"/native/*.o blood0.res -lsynchronization -lbcrypt -lws2_32 -ld3d12 \
            -ldxgi -ldwrite -ldcomp -ldwmapi -limm32 -lole32 -loleaut32 -ldxguid -luser32 \
            -lgdi32 -lshlwapi -lshell32 -luuid -lcomdlg32 -lcomctl32 -ladvapi32
    )
done
cp -f "$tmp/gg.exe" "$tmp/lizard.exe" assets/bloodline.ico ../LICENSE out/
node scripts/windows-icon.cjs
(cd out && zip -q -X "$tmp/windows.zip" gg.exe lizard.exe bloodline.ico LICENSE)
cp -f "$tmp/windows.zip" out/
(cd out && shasum -a 256 windows.zip >windows.zip.sha256)
