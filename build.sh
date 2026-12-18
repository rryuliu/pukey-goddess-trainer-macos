#!/bin/zsh
set -eu
cd "${0:A:h}"
app="$(mktemp -d /private/tmp/GoddessTrainer.XXXXXX)/Goddess Trainer.app"
echo "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" Glass.iconset
swift Icon.swift
iconutil -c icns Glass.iconset -o "$app/Contents/Resources/Glass.icns"
cp Info.plist "$app/Contents/Info.plist"
cp -R en.lproj zh-Hans.lproj "$app/Contents/Resources/"
swiftc -O Memory.swift Trainer.swift -o "$app/Contents/MacOS/GoddessTrainer"
codesign --force -s - --entitlements Debug.plist "$app"
codesign --verify --strict --verbose=2 "$app"
