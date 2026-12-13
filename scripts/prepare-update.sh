#!/bin/bash
set -euo pipefail

if [[ $# -ne 3 ]]; then
    echo "Usage: bash scripts/prepare-update.sh /path/to/There.app /path/to/Sparkle/bin new-output-directory" >&2
    exit 1
fi

app=$1
tools=$2
output=$3
plist="$app/Contents/Info.plist"
account=pm.there.There.sparkle
version=$(plutil -extract CFBundleShortVersionString raw "$plist")

[[ $(plutil -extract CFBundleIdentifier raw "$plist") == pm.there.There ]]
[[ $(plutil -extract SUPublicEDKey raw "$plist") == "$("$tools/generate_keys" --account "$account" -p)" ]]
codesign --verify --strict --deep --all-architectures "$app"
xcrun stapler validate "$app"
spctl --assess -t exec -vv "$app"

mkdir "$output"
ditto -c -k --keepParent --sequesterRsrc "$app" "$output/There.zip"
"$tools/generate_appcast" --account "$account" \
    --download-url-prefix "https://github.com/dena-sohrabi/There/releases/download/v$version/" \
    "$output"
swift "$(dirname "$0")/verify-update.swift" "$plist" "$output"
