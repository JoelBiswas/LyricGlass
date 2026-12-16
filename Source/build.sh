#!/bin/zsh
set -euo pipefail
cd "${0:A:h}"
target="${PWD:h}/LyricGlass.app"
stage=$(mktemp -d "${PWD:h}/.lyricglass-build.XXXXXX")
bundle="$stage/LyricGlass.app"
trap '[[ -d "$stage/previous.app" ]] || rm -rf "$stage"' EXIT
mkdir -p "$bundle"/Contents/MacOS
mkdir -p "$bundle"/Contents/Resources
cp LyricGlass.icns DockIcon.png "$bundle"/Contents/Resources/
cp Info.plist "$bundle"/Contents/Info.plist
xcrun swiftc -swift-version 5 -enable-bare-slash-regex -parse-as-library -module-cache-path .build/module-cache \
    -target "$(uname -m)-apple-macosx13.0" -O LyricGlass.swift ZenBridge.swift LyricStage.swift LyricTiming.swift BassCapture.swift LyricParallax.swift EffectsPreview.swift LyricVFX.swift ParallaxMotion.swift ParallaxPatterns.swift AmbientEffects.swift LetterArt.swift PlayerHeader.swift PlayerWindow.swift SongProgress.swift CoverPalette.swift PowerPolicy.swift SettingsPanel.swift ThemeMatch.swift SongAnalysis.swift SmartTiming.swift VocalListener.swift \
    -o "$bundle"/Contents/MacOS/LyricGlass
codesign --force --sign - "$bundle"
codesign --verify --deep --strict "$bundle"
if [[ -e "$target" ]]; then
    mv "$target" "$stage/previous.app"
fi
if ! mv "$bundle" "$target"; then
    [[ ! -d "$stage/previous.app" ]] || mv "$stage/previous.app" "$target"
    exit 1
fi
rm -rf "$stage/previous.app"
echo "Built $target"
