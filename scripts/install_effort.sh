#!/usr/bin/env bash
# Install a prebuilt effort fork as current, leaving stable untouched.
set -euo pipefail

die() { printf 'install_effort: %s\n' "$*" >&2; exit 1; }

case $(uname -s) in
  Darwin) os=macos ;;
  Linux)  os=linux ;;
  *) die 'Expected macOS or Linux' ;;
esac
case $(uname -m) in
  arm64|aarch64) arch=aarch64 ;;
  x86_64|amd64)  arch=x86_64 ;;
  *) die 'Expected arm64 or x86_64' ;;
esac

asset="jcode-$os-$arch.tar.gz"
releases=https://github.com/xiaokuang95/jcode/releases
base=$releases/latest/download
pin=${JCODE_EFFORT_TAG:-}
tag_re='^effort-v[0-9A-Za-z][0-9A-Za-z._+-]*$'
if [[ -n $pin ]]; then
  [[ $pin =~ $tag_re ]] || die "Invalid JCODE_EFFORT_TAG: $pin"
  base=$releases/download/$pin
fi

builds=${JCODE_HOME:-$HOME/.jcode}/builds
current=$builds/current/jcode
launcher=$HOME/.local/bin/jcode
[[ $builds == /* && $HOME == /* ]] || die 'HOME and JCODE_HOME must be absolute paths'
for dir in "$builds/current" "$builds/shared-server" "$builds/versions"; do
  [[ ! -L $dir ]] || die "Refusing to follow symlink: $dir"
done
for link in "$current" "$launcher" "$builds/shared-server/jcode"; do
  [[ ! -e $link || -L $link ]] || die "Refusing to overwrite non-symlink: $link"
done
for marker in "$builds/current-version" "$builds/shared-server-version"; do
  [[ ! -L $marker && ( ! -e $marker || -f $marker ) ]] || die "Unsafe marker: $marker"
done

# Stage on the installation filesystem for atomic, no-clobber publication.
mkdir -p "$builds"
work=$(mktemp -d "$builds/.effort.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
for file in SHA256SUMS "$asset"; do
  curl -qfsSL --proto '=https' --retry 3 -o "$work/$file" "$base/$file"
done
expected=$(awk -v file="$asset" '$2 == file && NF == 2 {print $1}' "$work/SHA256SUMS")
if command -v sha256sum >/dev/null 2>&1; then
  actual=$(sha256sum < "$work/$asset")
else
  actual=$(shasum -a 256 < "$work/$asset")
fi
[[ ${actual%% *} == "$expected" ]] || die "SHA256 mismatch or missing checksum for $asset"

entries=$(tar -tzf "$work/$asset")
[[ $entries == jcode ]] || die 'Expected a single jcode file at the archive root'
tar -xOzf "$work/$asset" jcode > "$work/jcode"
[[ -s $work/jcode ]] || die 'Missing jcode executable'
chmod 755 "$work/jcode"

# The CLI emits a flat JSON object. Match whole scalar fields, including types.
report=$("$work/jcode" --no-update version --json </dev/null | tr ',{}' '\n')
field() {
  sed -nE "s/^[[:space:]]*\"$1\"[[:space:]]*:[[:space:]]*$2[[:space:]]*$/\\1/p" <<< "$report"
}
tag=$(field git_tag '"([^"]*)"')
hash=$(field git_hash '"([^"]*)"')
[[ $tag =~ $tag_re && ( -z $pin || $tag == "$pin" ) ]] || die "Unexpected git_tag: $tag"
[[ $hash =~ ^[0-9a-f]{7}$ ]] || die "Unexpected git_hash: $hash"
[[ $(field release_build '(true|false)') == false ]] || die 'Expected release_build=false'

version=$builds/versions/$hash
[[ ! -L $version ]] || die "Refusing to follow symlink: $version"
mkdir -p "$version" "$builds/current" "$HOME/.local/bin"
if [[ -e $version/jcode || -L $version/jcode ]]; then
  [[ -f $version/jcode && -x $version/jcode && ! -L $version/jcode ]] &&
    cmp -s "$work/jcode" "$version/jcode" || die "Conflicting binary at $version/jcode"
else
  ln "$work/jcode" "$version/jcode"
fi

ln -sfn "$version/jcode" "$current"
printf '%s\n' "$hash" > "$work/current-version"
mv -f "$work/current-version" "$builds/current-version"
ln -sfn "$current" "$launcher"
printf 'Installed %s (%s) at %s\n' "$tag" "$hash" "$launcher"
"$launcher" --no-update server promote "$hash" --json </dev/null
if [[ ${JCODE_SKIP_SERVER_RELOAD:-} != 1 ]]; then
  "$launcher" --no-update server reload --json </dev/null
fi
