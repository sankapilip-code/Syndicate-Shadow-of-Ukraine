#!/bin/sh
# Збирає оновлення для випуску на GitHub: game.pck і підписаний update.json
# Використання: tools/release.sh приватний_ключ.pem тека_для_файлів [мінімальна_версія_гри]
set -e
cd "$(dirname "$0")/.."
key=$1; out=$2; base=${3:-0.16.0}
version=$(sed -n 's/^const V = "\(.*\)"/\1/p' Scripts/version.gd)
mkdir -p "$out"
godot --headless --export-pack Windows "$(realpath "$out")/game.pck"
sha=$(sha256sum "$out/game.pck" | cut -d' ' -f1)
sig=$(printf '%s|%s|%s' "$version" "$base" "$sha" | openssl dgst -sha256 -sign "$key" | base64 -w0)
printf '{"version":"%s","min_base":"%s","sha256":"%s","sig":"%s"}\n' "$version" "$base" "$sha" "$sig" > "$out/update.json"
echo "$version: $(wc -c < "$out/game.pck") байт"
