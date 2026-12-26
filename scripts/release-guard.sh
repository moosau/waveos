# Sourced by release.sh: what is published is the commit that was sorted by risk, built and
# tested, and nothing else. A release takes an hour or more, in which someone else may commit
# or edit in the same folder.

# Stops unless the folder is exactly what this commit has: no other commit, no edit, and no
# file that Git was not told of, since vm.ps1 copies those into the VM as well.
#   guard_same <commit> <when, for the message>
guard_same() {
    local now changed
    now=$(git rev-parse HEAD) && changed=$(git status --porcelain --untracked-files=all) || { echo "Git does not answer" >&2; return 1; }
    if [ "$now" != "$1" ]; then
        echo "$2: there is another commit now (${now:0:12}, not ${1:0:12}); nothing was published" >&2
        git log --format='    %h %an: %s' "$1..$now" >&2 || true
        return 1
    fi
    if [ -n "$changed" ]; then
        echo "$2: files were changed or added that are in no commit; nothing was published" >&2
        printf '%s\n' "$changed" | sed 's/^/    /' >&2
        return 1
    fi
}

# Sets VERSION in a commit of its own, on top of the commit that was checked, and of nothing
# that another has made ready to commit. Leaves the commit to release in release_commit.
#   guard_version <version> <the commit checked>
guard_version() {
    guard_same "$2" "before VERSION is set" || return 1
    release_commit=$2
    if [ "$(cat VERSION)" != "$1" ]; then
        printf '%s\n' "$1" > VERSION
        git commit -q -m "$1." -- VERSION || return 1
        release_commit=$(git rev-parse HEAD)
        # Committed on top of one that came in between, it would take that one along.
        [ "$(git rev-parse HEAD^)" = "$2" ] || { echo "another commit came before VERSION's; nothing was published" >&2; return 1; }
    fi
    guard_same "$release_commit" "after VERSION was set"
}

# Whether the release signing key named by WAVEOS_RELEASE_SIGNING_KEY is usable: it exists,
# openssl is here to sign with it, and it is kept outside the repository. Its path alone is
# handed to openssl; its contents are never printed, copied or committed.
#   guard_signing_key
guard_signing_key() {
    local key=${WAVEOS_RELEASE_SIGNING_KEY:-} root path
    if [ -z "$key" ]; then
        echo "set WAVEOS_RELEASE_SIGNING_KEY to the release signing key kept outside the repository" >&2
        return 1
    fi
    if [ ! -f "$key" ]; then
        echo "there is no release signing key at $key" >&2
        return 1
    fi
    command -v openssl > /dev/null 2>&1 || { echo "openssl is not installed, so no release manifest can be signed" >&2; return 1; }
    root=$(cd "$(git rev-parse --show-toplevel)" && pwd -P) || { echo "Git does not answer" >&2; return 1; }
    path=$(cd "$(dirname "$key")" && printf '%s/%s\n' "$(pwd -P)" "$(basename "$key")") || {
        echo "the release signing key could not be found at $key" >&2
        return 1
    }
    case "$path" in
        "$root"/*) echo "the release signing key must be kept outside the repository" >&2; return 1 ;;
    esac
}

# Pushes this commit, by its name and not whatever main is by then, makes the release's
# tag on it, and attaches what machines install: the bundle built and tested for it, the
# source of the commit, and a manifest of both checksums, signed with the release key.
# The source archive, manifest and signature are made beside the bundle.
#   guard_publish <commit> <version> <notes> <bundle>
guard_publish() {
    local commit=$1 version=$2 notes=$3 bundle=$4 work source manifest signature bundle_sha source_sha
    guard_same "$commit" "before publishing" || return 1
    guard_signing_key || return 1
    case "$commit" in
        "" | *[!0-9a-f]*) echo "the release commit is not a full commit id" >&2; return 1 ;;
    esac
    if [ ${#commit} -ne 40 ]; then
        echo "the release commit is not a full commit id" >&2
        return 1
    fi
    case "$version" in
        "" | . | .. | *[!0-9A-Za-z._-]*) echo "the version is not a version" >&2; return 1 ;;
    esac
    work=$(dirname "$bundle")
    source=$work/waveos-$version-source.tar.gz
    manifest=$work/waveos-release.json
    signature=$work/waveos-release.json.sig
    rm -f "$source" "$manifest" "$signature"
    # The source of the release itself, under the folder its name says, packed without a
    # time or a name in it, so that the same commit always packs to the same bytes.
    if ! git archive --format=tar --prefix="waveos-$version/" "$commit" | gzip -n > "$source"; then
        rm -f "$source"
        echo "the source of the release could not be packed; nothing was published" >&2
        return 1
    fi
    bundle_sha=$(sha256sum "$bundle" | cut -d' ' -f1) || { rm -f "$source"; return 1; }
    source_sha=$(sha256sum "$source" | cut -d' ' -f1) || { rm -f "$source"; return 1; }
    if [ "$(printf '%s\n' "$bundle_sha" "$source_sha" | grep -Ecx '[0-9a-f]{64}')" != 2 ]; then
        rm -f "$source"
        echo "the bundle or the source could not be checksummed; nothing was published" >&2
        return 1
    fi
    {
        printf '{\n'
        printf '  "format": 1,\n'
        printf '  "repository": "moosau/waveos",\n'
        printf '  "tag": "v%s",\n' "$version"
        printf '  "version": "%s",\n' "$version"
        printf '  "commit": "%s",\n' "$commit"
        printf '  "assets": [\n'
        printf '    {\n'
        printf '      "name": "waveos-%s-bundle.tar.zst",\n' "$version"
        printf '      "sha256": "%s"\n' "$bundle_sha"
        printf '    },\n'
        printf '    {\n'
        printf '      "name": "waveos-%s-source.tar.gz",\n' "$version"
        printf '      "sha256": "%s"\n' "$source_sha"
        printf '    }\n'
        printf '  ]\n'
        printf '}\n'
    } > "$manifest"
    # Signed over the manifest's exact bytes: machines check this with the public key
    # installed at /usr/libexec/waveos-release-key.pem.
    if ! openssl dgst -sha256 -sign "$WAVEOS_RELEASE_SIGNING_KEY" -out "$signature" "$manifest" 2> /dev/null; then
        rm -f "$source" "$manifest" "$signature"
        echo "the release manifest could not be signed with WAVEOS_RELEASE_SIGNING_KEY; nothing was published" >&2
        return 1
    fi
    git push -q origin "$commit:refs/heads/main" || { rm -f "$source" "$manifest" "$signature"; return 1; }
    gh release create "v$version" --target "$commit" --title "WaveOS $version" --notes-file "$notes" \
        "$bundle" "$source" "$manifest" "$signature"
}
