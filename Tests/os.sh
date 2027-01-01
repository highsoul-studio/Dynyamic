# 시험이 맥과 윈도우에서 다르게 하는 것. Tests/cli.sh가 부른다. 윈도우는 Git Bash에서 돌린다(파이썬 3과 Swift의 clang이 있어야 한다)
case "$(uname)" in MINGW*|MSYS*) win=1 ;; *) win= ;; esac
# 파일을 혼자 쥐고 있기. 다른 프로그램이 쓰고 있는 것처럼 보이게 한다
lock() {
  python3 -I -c '
import sys, time
if sys.platform == "win32": import ctypes; ctypes.windll.kernel32.CreateFileW(sys.argv[1], 0xC0000000, 0, None, 4, 0, None)
else: import fcntl; f = open(sys.argv[1], "a"); fcntl.flock(f, fcntl.LOCK_EX)
print(flush=True); time.sleep(30)' "$1" > "$H/held" & hold=$!; until [ -s "$H/held" ]; do sleep 0.05; done
}
unlock() { kill $hold; wait $hold 2>/dev/null; }

if [ ! $win ]; then
H=$(mktemp -d); trap 'rm -rf "$H"' EXIT
D="$H/Library/Application Support/Dynyamic"; U=file://$H
APP=Dynyamic.app; CLI=Contents/MacOS/dynyamic; RUN=$CLI; R=$PWD/build/$APP/$CLI; W=$R; GUIDE=skill/SKILL.md; ALLOW="Bash($R *)"
S1=Ping; S2=Glass; S3=/System/Library/Sounds/Ping.aiff; ext=mp4; OS=14.0; ASK="macOS가 화면에서 묻습니다"
day() { date -v+"$1"d "$2"; }
noise() { afconvert -f mp4f -d aac /System/Library/Sounds/Glass.aiff "$1"; }
copy() { cp -R "build/$APP" "$1"; }
zip_name() { echo "Dynyamic-$1.zip"; }
put() { local k; case $1 in version) k=CFBundleShortVersionString ;; os) k=LSMinimumSystemVersion ;; id) k=CFBundleIdentifier ;; esac; plutil -replace $k -string "$2" "$N/Contents/Info.plist"; }
seal() { codesign -fs - "$N" 2>/dev/null; }
unseal() { :; }
sealed() { codesign --verify --deep --strict "$1"; }
zip_up() { ditto -c -k --keepParent "$N" "$H/up.zip"; }
py() { command -v python3; }
# json을 물으면 $1을 하고, 다른 것은 제대로 된 앱($G)에 넘기는 가짜 실행 파일
fake() { echo "#include <stdio.h>
#include <string.h>
#include <unistd.h>
#define RUN(...) { execl(__VA_ARGS__); return 1; }
int main(int c, char **v) { if (c > 1 && !strcmp(v[1], \"json\")) { $1 } execv(\"$G/$RUN\", v); return 1; }" | cc -xc - -o "$2"; }
command_ok() { [[ "$(DYNYAMIC_HOME=$H "$H/.local/bin/dynyamic" list 2>/dev/null)" == *"점심"* ]]; }
login_ok() { local p="$H/Library/LaunchAgents/studio.highsoul.dynyamic.plist"; plutil -lint -s "$p" 2>/dev/null && [[ "$(plutil -extract ProgramArguments.0 raw "$p")" = "$R" ]]; }

else
export MSYS_NO_PATHCONV=1 PYTHONUTF8=1
H=$(cygpath -m "$(mktemp -d)"); D="$H/AppData/Local/Dynyamic"; U=file:///$H
arch=x64; case "$(uname -s)" in *ARM64*) arch=arm64 ;; esac
APP=Dynyamic; CLI=dynyamic.exe; RUN=DynyamicApp.exe; here=$(cygpath -m "$PWD")/build/win-$arch/$APP; R=$here/$CLI; W=dynyamic; GUIDE=$here/resources/SKILL.md; ALLOW="Bash(dynyamic *), PowerShell(dynyamic *)"
S1=Alarm01; S2=chimes; S3=C:/Windows/Media/chord.wav; ext=wav; OS=10.0.19041; ASK="윈도우 설정에서"
# 시험하는 집마다 레지스트리의 자리가 따로 있다(Win.swift의 wireName, Reg.test)
REG="HKCU\\Software\\Dynyamic\\Test\\$(python3 -I -c '
import sys; h = 14695981039346656037
for b in sys.argv[1].replace("/", "\\").lower().encode(): h = (h ^ b) * 1099511628211 % 2**64
print(f"dynyamic-{h:x}", end="")' "$D")"
trap 'reg delete "$REG" /f >/dev/null 2>&1; rm -rf "$H"' EXIT
day() { date -d "$1 days" "$2"; }
noise() { cp C:/Windows/Media/chimes.wav "$1"; }
# 글꼴은 크고 이 시험과 상관없으므로 빼고 돌린다
info() { python3 -I -c '
import json, pathlib, sys
f = pathlib.Path(sys.argv[1]) / "resources/app.json"; d = json.loads(f.read_text("utf-8")); exec(sys.argv[2]); f.unlink(); f.write_text(json.dumps(d), "utf-8")' "$1" "$2"; }
copy() {
  if [ ! -d "$H/slim" ]; then mkdir "$H/slim"; tar -C "$here" --exclude '*.ttf' -cf - . | tar -C "$H/slim" -xf -
    info "$H/slim" 'd["files"] = [x for x in d["files"] if (pathlib.Path(sys.argv[1]) / x).exists()]'; fi
  cp -R "$H/slim" "$1"
}
zip_name() { echo "Dynyamic-$1-windows-$arch.zip"; }
put() { info "$N" "d['$1'] = '$2'"; }
seal() { [ -f "$N/WebView2Loader.dll" ] || cp "$here/WebView2Loader.dll" "$N/"; }
unseal() { rm "$N/WebView2Loader.dll"; }
sealed() { info "$1" 'assert all((pathlib.Path(sys.argv[1]) / x).exists() for x in d["files"])'; }
zip_up() { (cd "${N%/*}" && /c/Windows/System32/tar.exe -a --options zip:compression=store -cf "$H/up.zip" "$APP"); }
py() { cygpath -m "$(command -v python3)"; }
fake() { echo "#include <stdio.h>
#include <string.h>
#include <process.h>
#define RUN(...) return (int)_spawnl(_P_WAIT, __VA_ARGS__);
int main(int c, char **v) { if (c > 1 && !strcmp(v[1], \"json\")) { $1 } return (int)_spawnv(_P_WAIT, \"$G/$RUN\", v); }" > "$H/fake.c"; rm -f "$2"; "$(ls "$LOCALAPPDATA"/Programs/Swift/Toolchains/*/usr/bin/clang.exe | tail -1)" -w "$H/fake.c" -o "$2"; }
# 이름만으로 부를 수 있게 앱의 폴더가 PATH에 들어갔는가
command_ok() { [[ "$(reg query "$REG\\Environment" /v Path)" == *"$(cygpath -w "$here")"* ]]; }
login_ok() { [[ "$(reg query "$REG\\Run" /v Dynyamic 2>/dev/null)" == *"$(cygpath -w "$here")\\$RUN"* ]]; }
fi
