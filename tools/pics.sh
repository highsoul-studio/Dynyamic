#!/bin/zsh
# README 의 움직이는 그림을 만든다: docs/play/<이름>.webp   사용: tools/pics.sh [이름,이름…]
# ffmpeg(libwebp)가 있어야 한다. 앱을 만들거나 설치하는 데는 쓰지 않는다
set -e
cd "${0:A:h}/.."
rm -rf build/pics; mkdir -p build/pics docs/play
swiftc tools/pics.swift -o build/pics-tool
build/pics-tool "$PWD/web" "$PWD/build/pics" "$@"
# 윈도우 설치 창의 옆 그림. 움직이지 않는 다섯 장을 위아래로 잇는다
if [[ -d build/pics/setup-1 ]]; then
  ffmpeg -v error -y -i build/pics/setup-1/000.png -i build/pics/setup-2/000.png -i build/pics/setup-3/000.png -i build/pics/setup-4/000.png -i build/pics/setup-5/000.png -filter_complex vstack=inputs=5 -pix_fmt rgb24 win/setup/side.png
  rm -rf build/pics/setup-*
fi
for d in build/pics/*(/N); do
  n=${d:t}
  case $n in dress) w=1100;; large-*) w=900;; final-*) w=720;; small-*|peek-*) w=680;; cat|dog|rabbit|bear|duck) w=520;; *) w=400;; esac
  # compression_level 6 은 한 장에 몇 분이 걸리고 크기는 거의 같다
  ffmpeg -v error -y -framerate 12 -i $d/%03d.png -vf scale=$w:-2:flags=lanczos -c:v libwebp_anim -pix_fmt yuva420p -quality 50 -compression_level 4 -loop 0 docs/play/$n.webp &
done
wait
for d in build/pics/*(/N); do [[ -s docs/play/${d:t}.webp ]] || { print "못 만듦: ${d:t}"; exit 1 }; done
ls -l docs/play | awk 'NF > 8 {print $5, $9}'; du -sh docs/play
