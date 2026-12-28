#!/bin/sh
# Stage CMake payloads for a WaveOS base. This never invokes the system installer.
# sh distribution/debian/build.sh BUILD_ROOT OUTPUT_DIR [component ...]
set -eu
repo=$(cd "$(dirname "$0")/../.." && pwd)
build=$(cd "${1:?component build directory}" && pwd)
mkdir -p "${2:?output directory}"
output=$(cd "$2" && pwd)
shift 2
version=$(cat "$repo/VERSION")
arch=$(dpkg --print-architecture)
apps=$(awk '{print $1}' "$repo/core/components.tsv" | paste -sd ' ' -)
components="design $apps setup shell"
tmp=$(mktemp -d "$output/.stage.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
for name in ${*:-$components}; do
    case "$name" in
        ""|*[!a-z]*) echo "invalid component: $name" >&2; exit 1 ;;
    esac
    case " $components " in
        *" $name "*) ;;
        *) echo "unknown component: $name" >&2; exit 1 ;;
    esac
    package=waveos-$name
    path=$tmp/$package
    mkdir -p "$path/DEBIAN" "$tmp/debian"
    sh "$repo/tools/build/stage.sh" "$build" "$name" "$path"
    # Resolve ELF dependencies against the build system. QML runtime imports
    # and desktop integration are supplied by the matching WaveOS base.
    (
        cd "$tmp"
        printf 'Source: %s\n\nPackage: %s\nArchitecture: any\n' "$package" "$package" > debian/control
        find "$path" -type f \( -perm /111 -o -name '*.so' \) -print > candidates
        set --
        while IFS= read -r file; do
            if [ "$(od -An -tx1 -N4 "$file" | tr -d ' ')" = 7f454c46 ]; then
                set -- "$@" "$file"
            fi
        done < candidates
        [ "$#" -gt 0 ] || { echo "no binaries for $name" >&2; exit 1; }
        deps=$(dpkg-shlibdeps -O "$@")
        deps=${deps#shlibs:Depends=}
        [ "$name" = design ] || deps="waveos-design (= $version), $deps"
        cat > "$path/DEBIAN/control" <<EOF
Package: $package
Version: $version
Section: x11
Priority: optional
Architecture: $arch
Maintainer: WaveOS <waveos@localhost>
Depends: $deps
Description: WaveOS $name component for the matching desktop base
EOF
        # Publish a complete archive in one rename so inspectors never read a partial file.
        archive="${package}_${version}_${arch}.deb"
        dpkg-deb --root-owner-group --build "$path" "$tmp/$archive"
        mv -f "$tmp/$archive" "$output/$archive"
    )
done
