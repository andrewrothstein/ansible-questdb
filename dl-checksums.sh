#!/usr/bin/env sh
set -e
MIRROR=https://github.com/questdb/questdb/releases/download
DIR=$(mktemp -d)
trap 'rm -rf "$DIR"' EXIT

# prints the entry for one platform; returns 1 if upstream
# does not publish that platform for the version
dl()
{
    local ver=$1
    local dist=$2
    local os=$3
    local arch=$4
    local platform="${os}-${arch}"
    local file="questdb-${ver}-${dist}-${platform}.tar.gz"
    local url="${MIRROR}/${ver}/${file}"
    local lfile="${DIR}/${file}"
    local code
    code=$(curl -fsSL --proto '=https' --tlsv1.2 -o "$lfile" -w '%{http_code}' "$url" 2>/dev/null) || true
    if [ "$code" = "404" ]; then
        return 1
    fi
    if [ "$code" != "200" ]; then
        echo "ERROR: failed to download ${url} (http ${code})" >&2
        exit 1
    fi
    local hash
    hash=$(sha256sum "$lfile" | awk '{print $1}')
    rm -f "$lfile"
    if ! printf '%s' "$hash" | grep -Eq '^[0-9a-f]{64}$'; then
        echo "ERROR: no valid sha256 for ${url}" >&2
        exit 1
    fi
    printf "    # %s\n" "$url"
    printf "    %s: sha256:%s\n" "$platform" "$hash"
}

dl_ver() {
    local ver=$1
    local linux=0
    printf "  '%s':\n" "$ver"
    # the platform set and arch naming (amd64 -> x86-64 as of 8.1.1)
    # changed over time; only linux is always published
    dl "$ver" rt freebsd amd64 || true
    if dl "$ver" rt linux amd64; then linux=1; fi
    if dl "$ver" rt linux x86-64; then linux=1; fi
    dl "$ver" rt osx amd64 || true
    dl "$ver" rt windows amd64 || true
    dl "$ver" rt windows x86-64 || true
    if [ "$linux" -ne 1 ]; then
        echo "ERROR: no linux runtime archive found for ${ver}" >&2
        exit 1
    fi
}

for v in "${@:-10.2.0}"; do
    dl_ver "$v"
done
