#!/bin/zsh
# 빌드해서 응용 프로그램 폴더에 넣고 켠다. 「로그인할 때 실행」은 앱이 처음 열릴 때 묻는다. 새 버전으로 바꿀 때도 이것을 다시 돌린다
set -e
cd "${0:A:h}"
./build.sh
id=studio.highsoul.dynyamic app=/Applications/Dynyamic.app
exe=$app/Contents/MacOS/dynyamic plist=~/Library/LaunchAgents/$id.plist
# 옛 앱 옆에 먼저 다 복사한다. 여기서 틀리면(권한, 빈자리) 옛 앱은 켜진 채 그대로다
rm -rf $app.new
ditto build/Dynyamic.app $app.new
# 켜져 있는 앱을 끄고 정말 꺼질 때까지 기다린다
launchctl bootout gui/$UID/$id 2>/dev/null || true
pkill -f "^$exe\$" || true
for i in {1..50}; do launchctl print gui/$UID/$id >/dev/null 2>&1 || pgrep -f "^$exe\$" >/dev/null || break; sleep 0.1; done

rm -rf $app
mv $app.new $app
if [ -f $plist ]; then launchctl bootstrap gui/$UID $plist; else open $app; fi
echo "installed: $app"
