#!/bin/bash
# 앱을 빈 임시 홈에서 정말 켜고, 명령으로 앱을 다뤄 본다(노치에 카드가 몇 초 뜬다). 사용: Tests/app.sh [window]  (먼저 ./build.sh)
#   window를 붙이면 설정 창과 삭제 확인 창까지 띄운다. 이 둘은 앞으로 나와 쓰던 창을 가린다.
set -u
cd "$(dirname "$0")/.."
export DYNYAMIC_HOME=$(mktemp -d)
R=$PWD/build/Dynyamic.app/Contents/MacOS/dynyamic; n=0; bad=0
trap '"$R" quit >/dev/null 2>&1; rm -rf "$DYNYAMIC_HOME"' EXIT
mkdir -p "$DYNYAMIC_HOME/Library/Application Support/Dynyamic"
echo '{"lang":"ko","sound":"off","news":false}' > "$DYNYAMIC_HOME/Library/Application Support/Dynyamic/settings.json"   # news가 있으면 이미 물어본 것이라 처음 켤 때의 설정 창이 뜨지 않는다
t() { want=$1; shift; o=$("$R" "$@" 2>&1); c=$?; n=$((n+1)); [ $c = $want ] || { bad=$((bad+1)); echo "NG  $*: $c $o"; }; }   # t 바라는 결과 명령…
until_ok() { for _ in 1 2 3 4 5 6 7 8; do "$R" "$@" >/dev/null 2>&1 && return; sleep 0.5; done; n=$((n+1)); bad=$((bad+1)); echo "NG  $*: 4초 안에 되지 않음"; }
update() (   # update crash|hang: 새 앱이 켜지지 않거나 켜지다 멈추면 되돌리고, 잘 켜지면 바꾼다. 틀린 수를 돌려준다
  export DYNYAMIC_HOME=$(mktemp -d) DYNYAMIC_FEED; H=$DYNYAMIC_HOME; D="$H/Library/Application Support/Dynyamic"; DYNYAMIC_FEED=file://$H/feed.json; ng=0
  mkdir -p "$D" "$H/old" "$H/new" "$H/good.app/Contents/MacOS"; echo '{"lang":"ko","news":false,"recurring":[{"time":"09:30","days":["wed"],"name":"주간 회의"}],"oneoff":[{"date":"2099-01-01","time":"10:00","name":"먼 약속"}]}' > "$H/real.json"; k=$(shasum < "$H/real.json")
  ln -s "$H/real.json" "$D/settings.json"   # 설정 파일을 다른 곳에 두고 이어 둔 사람
  A="$H/old/Dynyamic.app/Contents/MacOS/dynyamic"; N="$H/new/Dynyamic.app/Contents"
  trap '"$A" quit >/dev/null 2>&1; sleep 1; hdiutil detach -quiet -force "$H/old" 2>/dev/null; rm -rf "$H"' EXIT
  [ $1 = hang ] || { hdiutil create -quiet -size 60m -fs APFS -volname dyny "$H/d.dmg" && hdiutil attach -quiet -nobrowse -mountpoint "$H/old" "$H/d.dmg" || echo "NG  시험용 디스크"; }   # 앱과 홈이 다른 디스크에 있는 사람
  cp -R build/Dynyamic.app "$H/old/"; cp -R build/Dynyamic.app "$H/new/"; v=$("$A" version)
  pack() { codesign -fs - "$H/new/Dynyamic.app" 2>/dev/null; rm -f "$H/up.zip"; ditto -c -k --keepParent "$H/new/Dynyamic.app" "$H/up.zip"
    echo "{\"tag_name\":\"v99.0.0\",\"assets\":[{\"name\":\"Dynyamic-99.0.0.zip\",\"browser_download_url\":\"file://$H/up.zip\",\"digest\":\"sha256:$(shasum -a 256 "$H/up.zip" | cut -d" " -f1)\"}]}" > "$H/feed.json"; }
  now() { o=$("$A" update now 2>&1); c=$?; }
  alike() { [[ -L "$D/settings.json" && "$(shasum < "$H/real.json")" = "$k" && "$(ls "$H/old")" = Dynyamic.app ]] && "$A" show small >/dev/null && "$A" card close >/dev/null; }
  plutil -replace CFBundleShortVersionString -string 99.0.0 "$N/Info.plist"; cp -R "$N/Resources" "$N/Info.plist" "$H/good.app/Contents/"; mv "$N/MacOS/dynyamic" "$H/good.app/Contents/MacOS/"
  [ $1 = hang ] && do="flock(open(\"$D/.lock\", O_CREAT | O_RDWR, 0644), LOCK_EX); for (;;) pause();" || do="write(open(\"$H/real.json\", O_WRONLY | O_TRUNC), \"{}\", 2); return 1;"   # 꺼지면서 알람까지 지우는 새 앱
  printf '#include <unistd.h>\n#include <fcntl.h>\n#include <sys/file.h>\nint main(int c, char **v) { if (c > 1) execv("%s", v); %s }' "$H/good.app/Contents/MacOS/dynyamic" "$do" | cc -xc - -o "$N/MacOS/dynyamic"; pack
  "$A" start >/dev/null
  if [ $1 = hang ]; then
    ( until [ -e "$D/backup/Dynyamic.app" ]; do sleep 0.1; done; "$R" add 2099-02-02 11:00 하나; sleep 6; "$R" add 2099-03-03 11:00 둘
      python3 -I -c 'import fcntl, sys; fcntl.flock(open(sys.argv[1]), fcntl.LOCK_EX | fcntl.LOCK_NB)' "$D/.update" && echo 잠기지 않음 > "$H/free" ) >/dev/null 2>&1 & w=$!; now; wait $w
    [[ $c = 1 && $o == *"되돌렸습니다"* && $("$A" version) = "$v" && -L "$D/settings.json" ]] && "$A" show small >/dev/null && "$A" card close >/dev/null || { ng=$((ng+1)); echo "NG  멈춘 앱 되돌리기: $c $o"; }
    o=$("$A" list 2>&1); [[ $o == *하나* && $o == *둘* ]] || { ng=$((ng+1)); echo "NG  바꾸는 사이에 넣은 알람이 사라짐"; }
    [ ! -e "$H/free" ] || { ng=$((ng+1)); echo "NG  바꾸는 동안 잠그지 않음"; }
    return $ng
  fi
  now; [[ $c = 1 && $o == *"되돌렸습니다"* && $("$A" version) = "$v" ]] && alike || { ng=$((ng+1)); echo "NG  되돌리기: $c $o"; }
  cp "$H/good.app/Contents/MacOS/dynyamic" "$N/MacOS/"; pack; kill -STOP $(pgrep -f "$H/old/Dynyamic.app"); now   # 옛 앱이 얼어 있어도 바꾼다
  [[ $c = 0 && $("$A" version) = 99.0.0 && ! -e "$D/backup/Dynyamic.app" ]] && alike || { ng=$((ng+1)); echo "NG  바꾸고 켜기: $c $o"; }
  return $ng
)
update crash & up=$!; update hang & uh=$!
again() (   # 5분 뒤 다시 · 소리 되풀이 · 새 버전 알림. 앱이 적는 기록을 보려고 직접 켠다. 소리는 들리지 않는 것을 쓴다
  export DYNYAMIC_HOME=$(mktemp -d) DYNYAMIC_FEED; H=$DYNYAMIC_HOME; J="$H/Library/Application Support/Dynyamic/today.json"; DYNYAMIC_FEED=file://$H/feed.json; ng=0
  echo '{"tag_name":"v99.0.0","assets":[{"name":"Dynyamic-99.0.0.zip","browser_download_url":"file:///none","digest":null}]}' > "$H/feed.json"
  python3 -I -c 'import sys, wave; w = wave.open(sys.argv[1], "wb"); w.setparams((1, 2, 8000, 0, "NONE", "")); w.writeframes(bytes(3200))' "$H/quiet.wav"
  { "$R" lang ko; "$R" set sound "$H/quiet.wav"; "$R" set repeat on; "$R" set news off; "$R" remind set 5 center; "$R" add "$(date -v+3M +%H:%M)" 시험; } >/dev/null 2>&1
  "$R" > "$H/log" 2>&1 & trap '"$R" quit >/dev/null 2>&1; wait; rm -rf "$H"' EXIT
  y() { for _ in $(seq 50); do eval "$2" >/dev/null 2>&1 && return; sleep 0.5; done; ng=$((ng+1)); echo "NG  $1"; }   # y 이름 될 때까지 볼 것
  no() { eval "$2" >/dev/null 2>&1 && { ng=$((ng+1)); echo "NG  $1"; }; }
  rings() { grep -c ' ring$' "$H/log"; }
  y '마지막 카드의 소리 되풀이' '[ $(rings) -ge 3 ]'
  no '켜지 않았는데 새 버전을 물어봄' 'grep " news" "$H/log"'; "$R" set news on >/dev/null; y '새 버전 알림' 'grep " news 99.0.0" "$H/log"'
  y '5분 뒤 다시' '"$R" card snooze'; no '카드가 없는데 5분 뒤 다시' '"$R" card snooze'; b=$(rings)
  y 'json의 again_at' '"$R" json | grep "again_at.*:[0-9][0-9]"'; y '목록의 다시 뜰 때' '"$R" list | grep "시험.*에 다시"'; no '미룬 동안 놓친 것으로 침' '"$R" list | grep 놓침'
  sleep 5; [ "$(rings)" = "$b" ] || { ng=$((ng+1)); echo "NG  미룬 동안 소리가 남"; }
  python3 -I -c 'import json, sys, time; p = sys.argv[1]; d = json.load(open(p)); d["later"] = {k: time.time() - 978307200 for k in d["later"]}; json.dump(d, open(p, "w"))' "$J"
  y '때가 되면 카드가 다시 뜸' '"$R" card fold'; y '접은 카드에서 5분 뒤 다시' '"$R" card snooze'
  y '미룬 것을 완료' '"$R" done'; no '완료했는데 again_at이 남음' '"$R" json | grep "again_at.*:[0-9][0-9]"'
  return $ng
)
again & ag=$!
link() (   # 투때가 넘긴 할 일: 읽었다고 답하고, 그 시각에 카드를 띄우고, 투때에서 끝내면 닫고, 여기서 끝낸 것은 답 파일에 적는다
  export DYNYAMIC_HOME=$(mktemp -d); H=$DYNYAMIC_HOME; D="$H/Library/Application Support/Dynyamic"; mkdir -p "$D"; A="$D/tooddae-done.json"; ng=0
  echo '{"lang":"ko","news":false,"reminders":[{"lead":5,"kind":"center"}]}' > "$D/settings.json"
  hand() { python3 -I -c 'import datetime, json, os, sys; p, done = sys.argv[1], sys.argv[2] == "1"; t = datetime.datetime.now() + datetime.timedelta(minutes=4)
if os.path.exists(p): i = json.load(open(p))["items"][0]
else: i = {"id": "x", "date": t.strftime("%Y-%m-%d"), "time": t.strftime("%H:%M"), "name": "치과"}
i["done"] = done; at = datetime.datetime.now(datetime.timezone.utc).isoformat(timespec="milliseconds").replace("+00:00", "Z")
json.dump({"v": 1, "at": at, "items": [i]}, open(p + ".t", "w")); os.replace(p + ".t", p); print(at)' "$D/tooddae.json" $1; }
  ans() { plutil -extract "$1" raw -o - "$A" 2>/dev/null; }
  y() { for _ in $(seq 20); do eval "$2" >/dev/null 2>&1 && return; sleep 0.5; done; ng=$((ng+1)); echo "NG  $1"; }
  at=$(hand 0); "$R" start >/dev/null 2>&1; trap '"$R" quit >/dev/null 2>&1; sleep 1; rm -rf "$H"' EXIT
  y '읽은 목록을 답함' '[ "$(ans seen)" = "$at" ]'
  y '투때의 할 일로 마지막 카드가 뜸' '"$R" card fold'
  hand 1 >/dev/null; y '투때에서 끝내면 카드가 닫힘' '! "$R" card open'
  hand 0 >/dev/null; y '투때에서 다시 열면 카드가 뜸' '"$R" card fold || "$R" card open'
  "$R" done >/dev/null 2>&1; y '여기서 끝낸 것을 답함' '[ "$(ans done.0.id)$(ans done.0.done)" = xtrue ]'; y '끝내면 카드가 닫힘' '! "$R" card open'
  sleep 1; hand 0 >/dev/null; y '끝낸 뒤 투때에서 다시 열면 카드가 뜸' '"$R" card fold || "$R" card open'
  "$R" set tooddae off >/dev/null 2>&1; y '연결을 끄면 답함' '[ "$(ans on)" = false ]'; y '연결을 끄면 카드가 닫힘' '! "$R" card open'
  return $ng
)
link & lk=$!
t 1 show next; t 0 quit; t 0 start; t 0 show next; t 0 start
t 0 show next; t 0 show pet; t 0 card close; t 1 card close; t 1 card fold; t 1 card open
t 0 show large; t 0 card close
soon=$(date -v+3M +%H:%M)
t 0 remind set 5 small 1 center; t 0 add "$soon" 시험; until_ok card close; t 1 card close; t 0 show next   # 진짜 카드가 뜬 때. 그 단계만 닫힌다
t 0 remind set 5 center; until_ok card fold; t 1 card fold; t 1 show pet; t 0 card open; t 1 card close
t 0 done; sleep 3.5; t 1 card open
# 새 버전이 명령은 듣는데 앱으로는 켜지지 않으면 옛 앱과 알람으로 되돌리고 다시 켠다. 잘 켜지면 옛 앱을 치운다. 위의 시험과 다른 홈에서 함께 돌았다
wait $up; r=$?; n=$((n+2)); bad=$((bad+r)); wait $uh; r=$?; n=$((n+3)); bad=$((bad+r)); wait $ag; r=$?; n=$((n+13)); bad=$((bad+r)); wait $lk; r=$?; n=$((n+9)); bad=$((bad+r))
hello() (   # 처음 켜면 설정 창이 앞에 뜨고 두 가지를 묻는다. 답하지 않아도 다시 묻지 않는다
  export DYNYAMIC_HOME=$(mktemp -d); trap '"$R" quit >/dev/null 2>&1; sleep 1; rm -rf "$DYNYAMIC_HOME"' EXIT; j="$DYNYAMIC_HOME/Library/Application Support/Dynyamic/settings.json"
  "$R" start >/dev/null; for _ in 1 2 3 4 5 6 7 8; do grep -q '"news" *: *false' "$j" 2>/dev/null && return; sleep 0.5; done; echo "NG  처음 켤 때의 물음"; return 1
)
[ "${1:-}" = window ] && { n=$((n+1)); hello || bad=$((bad+1)); }
[ "${1:-}" = window ] && for p in alarm cards look ai general; do t 0 show settings $p; sleep 0.6; done && { t 0 uninstall; sleep 1; t 0 uninstall; }
t 0 quit; t 1 show next; t 0 quit
echo "app: $((n-bad))/$n"; [ $bad = 0 ]
