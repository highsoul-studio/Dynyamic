#!/bin/zsh
# assets/AppIcon.icon 을 고친 뒤 돌린다(Xcode 26 이상). macOS 26부터 쓰는 Assets.car 와 그 전에 쓰는 AppIcon.icns 를 만든다.
# 만든 파일을 함께 커밋한다: 오래된 Xcode 로 앱을 빌드하는 사람은 .icon 을 읽지 못한다
set -e
cd "${0:A:h}/.."
mkdir -p build
# 경로는 모두 절대 경로로 준다: actool 은 다른 폴더에서 도는 도우미에게 일을 넘겨 상대 경로가 어긋난다
out=$(xcrun actool $PWD/assets/AppIcon.icon --compile $PWD/assets --app-icon AppIcon --target-device mac --platform macosx \
  --minimum-deployment-target 14.0 --output-partial-info-plist $PWD/build/icon.plist) || { echo "$out" >&2; exit 1; }
ls -l assets/Assets.car assets/AppIcon.icns
