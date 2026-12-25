#!/bin/zsh
# README 의 움직이는 그림을 만든다: docs/play/<이름>.webp   사용: tools/pics.sh [이름,이름…]
# ffmpeg(libwebp)가 있어야 한다. 앱을 만들거나 설치하는 데는 쓰지 않는다
set -e
cd "${0:A:h}/.."
rm -rf build/pics; mkdir -p build/pics docs/play
swiftc tools/pics.swift -o build/pics-tool
build/pics-tool "$PWD/web" "$PWD/build/pics" "$@"
for d in build/pics/*(/); do
  n=${d:t}
  case $n in dress) w=1100;; large-*) w=900;; final-*) w=720;; small-*|peek-*) w=680;; cat|dog|rabbit|bear|duck) w=520;; *) w=400;; esac
  # compression_level 6 은 한 장에 몇 분이 걸리고 크기는 거의 같다
  ffmpeg -v error -y -framerate 12 -i $d/%03d.png -vf scale=$w:-2:flags=lanczos -c:v libwebp_anim -pix_fmt yuva420p -quality 50 -compression_level 4 -loop 0 docs/play/$n.webp &
done
wait
for d in build/pics/*(/); do [[ -s docs/play/${d:t}.webp ]] || { print "못 만듦: ${d:t}"; exit 1 }; done
ls -l docs/play | awk 'NF > 8 {print $5, $9}'; du -sh docs/play
