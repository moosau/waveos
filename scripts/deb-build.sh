# Shared by the scripts that build one of Ubuntu's packages with this repo's changes on
# top (scripts/build-patched.sh, login/sddm/build.sh, login/kscreenlocker/build.sh), and
# sourced by them, not run:
#
#   deb_key <source package> <file or directory>...   prints what the build is made from
#   deb_unchanged <work directory> <key>               true when that was built already
#   deb_build                                          builds the package in the current
#                                                      directory, fast
#   deb_done <work directory> <key>                    keeps the packages, not the rest
#
# A package is built again only when Ubuntu's source version, or anything of this repo it
# is built with, has changed; most updates change neither, and keep the packages built
# before, under $WAVEOS_BUILD_DIR.

# Ubuntu's newest source version of the package, and the content of everything given.
deb_key() {
    package=$1
    shift
    version=$(apt-cache showsrc --only-source "$package" 2> /dev/null | sed -n 's/^Version: //p' | sort -V | tail -n 1)
    {
        echo "$package $version"
        for input in "$@"; do
            if [ -d "$input" ]; then
                (cd "$input" && find . -type f -print0 | LC_ALL=C sort -z | xargs -0 sha256sum)
            else
                sha256sum < "$input"
            fi
        done
    } | sha256sum | cut -d' ' -f1
}

deb_unchanged() {
    [ -f "$1/built-from" ] && [ "$(cat "$1/built-from")" = "$2" ] && ls "$1"/*.deb > /dev/null 2>&1
}

# On every processor, as Ubuntu's debhelper builds by itself, and through ccache, which
# gives back what was compiled before for any file that has not changed. Otherwise as
# Ubuntu builds it: without its link-time optimisation a library no longer exports every
# symbol its package says it does, and the package's own check stops the build.
deb_build() {
    jobs=$(nproc)
    if command -v ccache > /dev/null; then
        PATH="/usr/lib/ccache:$PATH"
        # Named outright: the package's build gives itself a HOME of its own, inside the
        # source, which goes with it, and ccache would keep what it compiled there.
        CCACHE_DIR=${CCACHE_DIR:-$HOME/.cache/ccache}
        export PATH CCACHE_DIR CMAKE_C_COMPILER_LAUNCHER=ccache CMAKE_CXX_COMPILER_LAUNCHER=ccache
    fi
    DEB_BUILD_OPTIONS="nocheck parallel=$jobs" dpkg-buildpackage -b -uc -us "-j$jobs"
}

# The unpacked source and its build are gigabytes, and are not needed again: only the
# packages are kept, with what they were built from.
deb_done() {
    echo "$2" > "$1/built-from"
    find "$1" -mindepth 1 -maxdepth 1 -type d -exec rm -rf {} +
}
