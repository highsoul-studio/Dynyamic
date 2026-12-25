#!/bin/zsh
# 시험을 돌린 뒤 앱을 만든다. 결과: build/Dynyamic.app   사용: ./build.sh
# 내려받기용은 ./build.sh --release (Apple 칩·Intel 겸용, build/Dynyamic-<판>.zip)
set -e
cd "${0:A:h}"
if ! xcrun --find swiftc >/dev/null 2>&1; then
  echo "Xcode 명령줄 도구가 필요합니다. xcode-select --install 을 실행해 설치한 뒤 다시 실행해 주세요." >&2
  exit 1
fi
version=1.0.0 app=build/Dynyamic.app
# -O는 쓰지 않는다: 최적화하면 맞는 값의 비교가 틀리게 나오는 경우가 있었다 (Swift 6.2.1)
archs=($(uname -m)); [ "$1" = --release ] && archs=(arm64 x86_64)
swift=(swiftc -swift-version 5 -target)
mkdir -p build
jobs=()
$swift $(uname -m)-apple-macos14.0 Sources/Core.swift Tests/main.swift -o build/core-tests & jobs+=$!
for a in $archs; do $swift $a-apple-macos14.0 Sources/*.swift -o build/dynyamic-$a & jobs+=$!; done
for j in $jobs; do wait $j; done
build/core-tests web
rm -rf $app
mkdir -p $app/Contents/{MacOS,Resources}
lipo -create build/dynyamic-${^archs} -output $app/Contents/MacOS/dynyamic
rm build/dynyamic-${^archs}
cp -R web skill/SKILL.md $app/Contents/Resources/
cp LICENSE $app/Contents/Resources/LICENSE.txt
cp assets/AppIcon.icns assets/Assets.car $app/Contents/Resources/   # 만드는 법: tools/icon.sh
cat > $app/Contents/Info.plist <<P
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleIdentifier</key><string>studio.highsoul.dynyamic</string>
  <key>CFBundleName</key><string>Dynyamic</string>
  <key>CFBundleExecutable</key><string>dynyamic</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundleIconName</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$version</string>
  <key>CFBundleVersion</key><string>$version</string>
  <key>CFBundleDevelopmentRegion</key><string>en</string>
  <key>CFBundleLocalizations</key><array><string>en</string><string>ko</string><string>ja</string><string>zh-Hans</string><string>zh-Hant</string></array>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSUIElement</key><true/>
  <key>NSHumanReadableCopyright</key><string>© 2026 HIGHSOUL STUDIO. Dynyamic License 1.0.</string>
</dict></plist>
P
codesign --force --sign - $app 2>/dev/null
echo "built: $PWD/$app"
[ "$1" = --release ] || exit 0
zip=build/Dynyamic-$version.zip
rm -f $zip; ditto -c -k --keepParent $app $zip
echo "zip:   $PWD/$zip"
