#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$repo_root"

prefetch_sri() {
  local url="$1"
  nix store prefetch-file --json --hash-type sha256 "$url" |
    python3 -c 'import json, sys; print(json.load(sys.stdin)["hash"])'
}

updated_labels=()
updated_packages=()

update_palemoon() {
  local file="pkgs/palemoon/default.nix"
  local listing filename version url hash current

  listing="$(curl -fsSL --retry 3 --retry-delay 2 'https://ftp2.palemoon.org/avx/linux/')"
  filename="$(
    grep -oE 'palemoon-[0-9][^"<>]*\.linux-x86_64-sse2_gtk3\.tar\.xz' <<<"$listing" |
      sort -Vu |
      tail -n 1
  )"

  if [[ -z "$filename" ]]; then
    echo "error: could not find a Pale Moon sse2-gtk3 archive" >&2
    return 1
  fi

  version="${filename#palemoon-}"
  version="${version%.linux-x86_64-sse2_gtk3.tar.xz}"
  current="$(sed -nE 's/^[[:space:]]*version = "([^"]+)";/\1/p' "$file" | head -n 1)"

  if [[ "$version" == "$current" ]]; then
    echo "palemoon is already up to date ($current)"
    return 0
  fi

  url="https://ftp2.palemoon.org/avx/linux/${filename}"
  echo "updating palemoon: $current -> $version"
  hash="$(prefetch_sri "$url")"

  sed -i -E "s|^([[:space:]]*version = )\"[^\"]*\";|\1\"${version}\";|" "$file"
  sed -i -E "s|^([[:space:]]*hash = )\"sha256-[^\"]*\";|\1\"${hash}\";|" "$file"

  updated_packages+=("palemoon")
  updated_labels+=("palemoon ${version}")
}

update_basilisk() {
  local file="pkgs/basilisk/default.nix"
  local page url filename build_id release hash
  local current_release current_build_id

  page="$(curl -fsSL --retry 3 --retry-delay 2 'https://basilisk-browser.org/download.html')"

  url="$(
    grep -oE 'https://dl\.basilisk-browser\.org/basilisk-[0-9]+\.linux-x86_64-gtk3\.tar\.xz' <<<"$page" |
      head -n 1
  )"
  release="$(
    grep -oE 'Current release: [0-9][0-9.]*' <<<"$page" |
      head -n 1 |
      sed -E 's/.* ([0-9][0-9.]*)$/\1/'
  )"

  if [[ -z "$url" || -z "$release" ]]; then
    echo "error: could not find the current Basilisk Linux x86_64 GTK3 archive" >&2
    return 1
  fi

  filename="${url##*/}"
  build_id="${filename#basilisk-}"
  build_id="${build_id%%.linux-x86_64-gtk3.tar.xz}"

  current_release="$(sed -nE 's/^[[:space:]]*release = "([^"]+)";/\1/p' "$file" | head -n 1)"
  current_build_id="$(sed -nE 's/^[[:space:]]*buildId = "([^"]+)";/\1/p' "$file" | head -n 1)"

  if [[ "$release" == "$current_release" && "$build_id" == "$current_build_id" ]]; then
    echo "basilisk is already up to date ($current_release, build $current_build_id)"
    return 0
  fi

  echo "updating basilisk: $current_release ($current_build_id) -> $release ($build_id)"
  hash="$(prefetch_sri "$url")"

  sed -i -E "s|^([[:space:]]*release = )\"[^\"]*\";|\1\"${release}\";|" "$file"
  sed -i -E "s|^([[:space:]]*buildId = )\"[^\"]*\";|\1\"${build_id}\";|" "$file"
  sed -i -E "s|^([[:space:]]*hash = )\"sha256-[^\"]*\";|\1\"${hash}\";|" "$file"

  updated_packages+=("basilisk")
  updated_labels+=("basilisk ${release}")
}

update_palemoon
update_basilisk

if [[ ${#updated_packages[@]} -eq 0 ]]; then
  echo "all browser packages are up to date"
  if [[ -n "${GITHUB_OUTPUT:-}" ]]; then
    echo "changed=false" >> "$GITHUB_OUTPUT"
  fi
  exit 0
fi

for pkg in "${updated_packages[@]}"; do
  echo "building $pkg..."
  out_path="$(nix build --no-link --print-out-paths ".#${pkg}")"
  echo "built $pkg: $("$out_path/bin/$pkg" --version | head -n 1)"
done

summary="$(printf '%s, ' "${updated_labels[@]}")"
summary="${summary%, }"

if [[ -n "${GITHUB_OUTPUT:-}" ]]; then
  {
    echo "changed=true"
    echo "summary=${summary}"
    echo "body<<EOF"
    printf 'Automated update of browser packages:\n\n'
    printf -- '- %s\n' "${updated_labels[@]}"
    echo
    printf 'All updated packages were built successfully with `nix build`.\n'
    echo "EOF"
  } >> "$GITHUB_OUTPUT"
fi
