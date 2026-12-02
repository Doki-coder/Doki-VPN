#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
target="$root/assets/maps/world-110m.geojson"
tmp="$target.tmp"
url='https://raw.githubusercontent.com/datasets/geo-boundaries-world-110m/main/countries.geojson'

mkdir -p "$(dirname "$target")"
curl --fail --location --retry 3 --output "$tmp" "$url"
if ! jq -e '.type == "FeatureCollection" and (.features | length) > 0' "$tmp" >/dev/null; then
  rm -f "$tmp"
  printf '%s\n' 'Downloaded map data is invalid or empty.' >&2
  exit 1
fi
mv "$tmp" "$target"
printf 'Installed world map data: %s bytes\n' "$(wc -c < "$target" | tr -d ' ')"
