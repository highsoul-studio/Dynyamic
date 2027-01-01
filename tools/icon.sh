#!/bin/zsh
# assets/AppIcon.icon 을 고친 뒤 돌린다(Xcode 26 이상). macOS 26부터 쓰는 Assets.car 와 그 전에 쓰는 AppIcon.icns 를 만든다.
# 만든 파일을 함께 커밋한다: 오래된 Xcode 로 앱을 빌드하는 사람은 .icon 을 읽지 못한다
set -e
cd "${0:A:h}/.."
mkdir -p build
# 경로는 모두 절대 경로로 준다: actool 은 다른 폴더에서 도는 도우미에게 일을 넘겨 상대 경로가 어긋난다
out=$(xcrun actool $PWD/assets/AppIcon.icon --compile $PWD/assets --app-icon AppIcon --target-device mac --platform macosx \
  --minimum-deployment-target 14.0 --output-partial-info-plist $PWD/build/icon.plist) || { echo "$out" >&2; exit 1; }
# 윈도우의 아이콘: 같은 원본을 크게 뽑아 크기별 PNG를 .ico 하나로 묶는다
rm -rf build/ico; mkdir -p build/ico
"$(xcode-select -p)/../Applications/Icon Composer.app/Contents/Executables/ictool" $PWD/assets/AppIcon.icon --export-image --output-file $PWD/build/ico/a.png --platform macOS --rendition Default --width 512 --height 512 --scale 2 >/dev/null
for s in 16 20 24 32 40 48 64 128 256; do
  ffmpeg -v error -y -i build/ico/a.png -vf "scale=${s}:${s}:flags=area" -pix_fmt rgba build/ico/$s.png
done
python3 -I - win/app.ico build/ico/{16,20,24,32,40,48,64,128,256}.png <<'P'
import struct, sys
d = [open(p, "rb").read() for p in sys.argv[2:]]
at, head = 6 + 16 * len(d), struct.pack("<3H", 0, 1, len(d))
for b in d:
    w = struct.unpack(">I", b[16:20])[0]
    head += struct.pack("<4B2H2I", w % 256, w % 256, 0, 0, 1, 32, len(b), at)
    at += len(b)
open(sys.argv[1], "wb").write(head + b"".join(d))
P
# Store 묶음(win/store)의 아이콘
rm -f win/store/*.png
for x in 50:StoreLogo 150:Square150x150Logo 300:Square150x150Logo.scale-200 44:Square44x44Logo 88:Square44x44Logo.scale-200 {24,32,48,256}:Square44x44Logo.targetsize-N_altform-unplated; do
  ffmpeg -v error -y -i build/ico/a.png -vf "scale=${x%%:*}:-1:flags=area" -pix_fmt rgba win/store/${${x#*:}/-N_/-${x%%:*}_}.png
done
ls -l assets/Assets.car assets/AppIcon.icns win/app.ico
