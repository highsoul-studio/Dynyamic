#!/bin/zsh
# 설정 창을 빈 임시 홈에서 눌러 보고 찍는다. 사용: Tests/settings.sh [behave|en|en-small|ko|ko-small …] (없으면 모두, 동시에)
set -e
cd "${0:A:h}/.."
t=build/settings-test/Contents; mkdir -p $t/MacOS $t/Resources build/shots
ln -sfn "$PWD/web" $t/Resources/web; ln -sf "$PWD/skill/SKILL.md" "$PWD/LICENSE" $t/Resources/
plutil -create xml1 $t/Info.plist; plutil -insert CFBundleShortVersionString -string 1.0.0 $t/Info.plist; plutil -insert CFBundleIdentifier -string settings-test $t/Info.plist; plutil -insert LSUIElement -bool true $t/Info.plist  # 이 표시가 없으면 창이 숨어 화면이 값을 받지 못한다
swiftc -swift-version 5 -target $(uname -m)-apple-macos14.0 Sources/{Core,Env,Update,SettingsView,Mac}.swift Tests/settings/main.swift -o $t/MacOS/settings-test
homes=$(mktemp -d); trap 'rm -rf "$homes"; defaults delete settings-test 2>/dev/null || true' EXIT
[ $# = 0 ] && set -- behave {en,ko,ja,zh,zh-Hant}{,-small}
jobs=(); for p in "$@"; do mkdir $homes/$p; DYNYAMIC_HOME=$homes/$p DYNYAMIC_FEED=file://$homes/$p/feed.json $t/MacOS/settings-test "$PWD/build/shots" $p & jobs+=$!; done
bad=0; for j in $jobs; do wait $j || bad=1; done; exit $bad
