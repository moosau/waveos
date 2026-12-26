# Sourced by the build.sh of each program built with CMake, just before it configures:
#
#   cmake_fresh <source directory> <build directory>
#
# A build directory is kept from one install to the next, so that only what changed is
# compiled again. CMake refuses one that was made for a source in another place, and the
# source is unpacked in another place when an update comes by another updater (an older
# updater's /var/cache/mos/update/source made the build directories that WaveOS's then met), or
# when this repo has moved. Such a build directory is started again, empty; ccache still
# gives back what was compiled.
cmake_fresh() {
    cache="$2/CMakeCache.txt"
    [ -f "$cache" ] || return 0
    made_for=$(sed -n 's/^CMAKE_HOME_DIRECTORY:INTERNAL=//p' "$cache")
    if [ "$made_for" != "$(cd "$1" && pwd -P)" ] && [ "$made_for" != "$(cd "$1" && pwd)" ]; then
        echo "The build directory $2 was made for $made_for; starting it again"
        rm -rf "$2"
    fi
}
