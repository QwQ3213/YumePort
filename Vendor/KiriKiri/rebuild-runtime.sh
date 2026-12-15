#!/bin/sh
set -eu

build_revision=23be2f0b20810824744dbf3ec8f2f1859b52e33f
engine_revision=78ed4992f43543bf19272117db7889d0bd2dc307
vcpkg_revision=8e8dfb4ba483886936ded5ca201b500b8d8b0096
vendor_dir=$(cd "$(dirname "$0")" && pwd)
helper="$vendor_dir/KiriKiriRuntime.app/Contents"

mkdir -p "${1:?Pass a build directory with no spaces}"
work_dir=$(cd "$1" && pwd)
case "$work_dir" in
    *' '*) echo 'FFmpeg requires a build directory without spaces.' >&2; exit 1 ;;
esac

download_source() {
    repository=$1
    revision=$2
    destination=$3
    mkdir -p "$destination"
    curl --fail --silent --show-error --location \
        "https://codeload.github.com/$repository/tar.gz/$revision" \
        --output "$work_dir/$revision.tar.gz"
    tar -xf "$work_dir/$revision.tar.gz" --strip-components 1 -C "$destination"
}

download_source krkrsdl3/krkrsdl3_build "$build_revision" "$work_dir/source"
download_source krkrsdl3/krkrsdl3 "$engine_revision" "$work_dir/source/cpp"
patch -p1 -d "$work_dir/source/cpp" < "$vendor_dir/bundle-resources-first.patch"
patch -p1 -d "$work_dir/source/cpp" < "$vendor_dir/cover-capture.patch"

export VCPKG_ROOT="$work_dir/vcpkg"
if [ ! -f "$VCPKG_ROOT/.git/config" ]; then
    git init -q "$VCPKG_ROOT"
fi
if ! git -C "$VCPKG_ROOT" cat-file -e "$vcpkg_revision^{commit}" 2>/dev/null; then
    git -C "$VCPKG_ROOT" fetch -q --depth 1 https://github.com/microsoft/vcpkg.git "$vcpkg_revision"
fi
git -C "$VCPKG_ROOT" checkout -q --detach "$vcpkg_revision"
"$VCPKG_ROOT/bootstrap-vcpkg.sh" -disableMetrics

export VCPKG_DOWNLOADS="$work_dir/downloads"
mkdir -p "$VCPKG_DOWNLOADS"
for architecture in arm64 x86_64; do
    build_dir="$work_dir/$architecture"
    cmake -S "$work_dir/source" -B "$build_dir" -G Ninja \
        "-DCMAKE_C_FLAGS=-ffile-prefix-map=$work_dir=/build/krkr" \
        "-DCMAKE_CXX_FLAGS=-ffile-prefix-map=$work_dir=/build/krkr" \
        -DMACOS=ON -DCMAKE_OSX_ARCHITECTURES="$architecture" \
        -DCMAKE_OSX_DEPLOYMENT_TARGET=14.0 -DCMAKE_BUILD_TYPE=Release -DUSE_RENDER_VK=OFF
    cmake --build "$build_dir" --parallel
done

mkdir -p "$helper/MacOS" "$helper/Resources/Res" "$helper/Resources/Notices"
build_arm="$work_dir/arm64/krkrsdl3"
build_intel="$work_dir/x86_64/krkrsdl3"
for executable in "$build_arm" "$build_intel"; do
    xcrun strip -x "$executable"
done
xcrun lipo -create "$build_arm" "$build_intel" -output "$helper/MacOS/krkrsdl3"
chmod 755 "$helper/MacOS/krkrsdl3"
cp "$work_dir/source/Res/DroidSansFallback.ttf" "$helper/Resources/Res/"
cp "$work_dir/source/cpp/LICENSE" "$helper/Resources/Notices/KiriKiri.txt"

for share in "$work_dir/arm64/vcpkg_installed/arm64-osx/share" "$work_dir/x86_64/vcpkg_installed/x64-osx/share"; do
    for notice in "$share"/*/copyright; do
        dependency=$(basename "$(dirname "$notice")")
        case "$dependency" in
            pkgconf|vcpkg-*) continue ;;
        esac
        cp "$notice" "$helper/Resources/Notices/$dependency.txt"
    done
done
