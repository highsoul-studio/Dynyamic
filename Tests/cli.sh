#!/bin/bash
# 명령(CLI) 시나리오 시험. 빈 임시 홈에서 돌므로 실제 설정은 건드리지 않는다. 사용: Tests/cli.sh  (먼저 ./build.sh)
set -u
cd "$(dirname "$0")/.."
. Tests/os.sh                                  # 맥과 윈도우가 다른 것: H D R W day put zip_up bad …
export DYNYAMIC_HOME=$H; mkdir -p "$D"
export DYNYAMIC_FEED=$U/feed.json     # 새 버전은 인터넷 말고 여기서 찾는다
feed() { echo "{\"tag_name\":\"v$1\",\"assets\":[{\"name\":\"$(zip_name "$1")\",\"browser_download_url\":\"$U/up.zip\"${2:+,\"digest\":\"sha256:$2\"}}]}" > "$H/feed.json"; }
echo '{"lang":"ko","recurring":[{"time":"09:30","days":["wed"],"name":"주간 회의"},{"time":"17:00","days":["mon","tue","wed","thu","fri"]}]}' > "$D/settings.json"
n=0; ng=0
chk() { n=$((n+1)); if eval "$2"; then :; else ng=$((ng+1)); echo "NG  $1: $o"; fi; }
run() { o=$("$R" "$@" 2>&1); c=$?; }
run remind;                         chk list    '[[ $o == *"10분 전 작은 카드 · 5분 전 큰 카드 · 2분 전 마지막 카드"* ]]'
run remind add 30 small;            chk add     '[[ $c = 0 && $o == *"30분 전 작은 카드 · 10분"* ]]'
run remind add 15 작은;             chk add-ko  '[[ $o == *"15분 전 작은 카드"* ]]'
run remind add 15 large;            chk dup     '[[ $c = 1 && $o == *"이미"* ]]'
run remind add 1 small;             chk after-center '[[ $c = 1 ]]'
run remind add 20 center;           chk two-center '[[ $c = 1 ]]'
run remind add 0 small;             chk zero-small '[[ $c = 1 ]]'
run remind add 61 small;            chk range   '[[ $c = 1 ]]'
run remind edit 15 kind=large;      chk edit-kind '[[ $o == *"15분 전 큰 카드"* ]]'
run remind edit 15 lead=12;         chk edit-lead '[[ $o == *"12분 전 큰 카드"* ]]'
run remind rm 12;                   chk rm      '[[ $c = 0 && $o != *"12분"* ]]'
run remind rm 44;                   chk rm-none '[[ $c = 1 ]]'
run remind rec=17:00;               chk rec-common '[[ $o == *"공통 시점을 씀"* ]]'
run remind add 45 small rec=17:00;  chk rec-add '[[ $o == *"17:00"* && $o == *"45분 전 작은 카드 · 30분"* ]]'
run rec;                            chk rec-tag '[[ $o == *"따로: 45·30·10·5·2분"* ]]'
run remind;                         chk common-kept '[[ $o == *"공통 카드 시점: 30분 전 작은 카드 · 10분"* ]]'
run remind reset rec=17:00;         chk rec-reset '[[ $o == *"공통 시점을 씀"* ]]'
run rec;                            chk rec-tag-gone '[[ $o != *"따로"* ]]'
run add 내일 11:30 배포;            run remind add 60 small once=내일,11:30; chk once '[[ $o == *"60분 전 작은 카드"* ]]'
run add 내일 11:30 회의;            run remind add 50 small once=내일,11:30; chk once-many-diff '[[ $c = 1 && $o == *"2개"* ]]'
run remind once=내일,11:30;          chk once-view-many '[[ $c = 0 ]]'
run remind reset once=내일,11:30;    chk once-reset-many '[[ $c = 0 && $o == *"공통 시점을 씀"* ]]'
run remind once=모레,11:30;         chk once-none '[[ $c = 1 ]]'
run remind reset;                   chk reset-common '[[ $c = 0 && $o == *"10분 전 작은 카드 · 5분 전 큰 카드 · 2분 전 마지막 카드"* ]]'
run set small 8;                    chk set-small-gone '[[ $c = 1 ]]'
run remind add 5;                   chk usage   '[[ $c = 1 ]]'
run holiday add $(day 40 '+%-m월 %-d일') $(day 50 '+%-m월 %-d일');  chk ko-date '[[ $c = 0 && $o == *"$(day 40 +%F)"* && $o == *"$(day 50 +%F)"* ]]'   # 오늘이 쉬는 날이 되면 아래 시험이 깨지므로 먼 날로 넣는다
# 캐릭터·배경
run look;                           chk look-list '[[ $o == *"who=cat coat=1 item=none bg=auto"* && $o == *"rabbit (모찌, 토끼)"* && $o == *"snow (눈)"* && $o == *"item (also, bear only): bee"* ]]'
run look who=bear coat=3 item=bee bg=night; chk look-set '[[ $c = 0 && $o == *"who=bear coat=3 item=bee bg=night"* ]]'
run look who=단추 "item=방울 목걸이"; chk look-name '[[ $c = 0 && $o == *"who=cat coat=1 item=bell bg=auto"* ]]'
run look who=고양이 item=방울 목걸이;  chk look-words '[[ $c = 0 && $o == *"who=cat coat=1 item=bell"* ]]'   # 따옴표 없이 두 낱말
run look who=fox;                   chk look-bad '[[ $c = 1 && $o == *"random"* ]]'
run look item=bee;                  chk look-foreign '[[ $c = 1 ]]'
run look bg=sea coat=9;             chk look-atomic '[[ $c = 1 ]]'
run look who=cat; run look dress=콩이,모찌 item=scarf; chk look-dress '[[ $c = 0 && $o == *"dog coat=1 item=scarf"* && $o == *"rabbit coat=1 item=scarf"* && $o == *"(who=cat)"* ]]'
run look dress=all item=bee;        chk look-dress-own '[[ $c = 1 && $o == *"bee: bear"* ]]'
run look;                           chk look-dress-atomic '[[ $o == *"rabbit coat=1 item=scarf"* && $o == *"bear coat=3 item=bee"* ]]'   # 하나라도 안 되면 아무도 바뀌지 않는다
run look dress=dog;                 chk look-dress-none '[[ $c = 1 ]]'
run look who=random;                chk look-random '[[ $c = 0 ]]'
run look coat=2;                    chk look-random-coat '[[ $c = 1 ]]'
run look dress=duck coat=2;         chk look-dress-random '[[ $c = 0 && $o == *"duck coat=2"* && $o == *"(who=random)"* ]]'
run look who=곰;                    chk look-kept '[[ $o == *"who=bear coat=3 item=bee bg=night"* ]]'
# 오늘 것: 완료한 시각에 다시 넣으면 새 알람, 오늘은 끝이면 알려 준다
run add 23:59 하나; run done 23:59; run list; chk done-tag '[[ $o == *"23:59 하나  ("* ]]'
run add 23:59 둘; run list;         chk done-again '[[ $o == *"23:59 하나 · 둘"* && $o != *"둘  ("* ]]'
run rec off 17:00   # 17시 앞뒤에 시험하면 이것이 「지금 것」이 된다
run done;                           chk done-far '[[ $c = 1 && $o == *"15:30"* ]]'   # 멀리 있는 알람을 말없이 끝내지 않는다
run off; run add 23:59 셋;          chk off-note '[[ $c = 0 && $o == *"dynyamic on"* ]]'
run on; run remove 23:59
# 지난 시각에 새로 넣은 알람은 완료가 아니다
run rec add 00:00 name=지난것 days=매일; run list; chk late-tag '[[ $o == *"지난것  (지난 시각에 넣음)"* ]]'
o=$("$R" json 2>/dev/null | python3 -c "import json,sys;t=[x for x in json.load(sys.stdin)['today'] if '지난것' in x['name']][0];print(t['done'],t['added_late'],t['missed'])"); chk late-json '[[ $o == "False True False" ]]'; run rec rm 00:00
# 완료 되돌리기
run undo;                           chk undo-none '[[ $c = 1 ]]'; run rec on 17:00
run add 23:58 넷; run done 23:58; run undo; chk undo '[[ $c = 0 && $o == *"23:58 넷"* ]]'
run list;                           chk undo-list '[[ $o == *"23:58 넷"* && $o != *"넷  ("* ]]'
# 조용히: 켜면 그 안의 알람은 뜨지 않는다고 알려 준다
run quiet;                          chk quiet-off '[[ $c = 0 && $o == *"꺼짐"* ]]'
run quiet 25:00;                    chk quiet-bad-time '[[ $c = 1 ]]'
run quiet 23:59;                    chk quiet-until '[[ $c = 0 && $o == *"23:59까지 조용히"* ]]'
run quiet 0:00;                     chk quiet-tomorrow '[[ $c = 0 && $o == *"내일 00:00까지 조용히"* ]]'
run quiet 0;                        chk quiet-range '[[ $c = 1 && $o == *"1~24"* ]]'
run quiet 24;                       chk quiet-on '[[ $c = 0 && $o == *"내일"*"까지 조용히"* ]]'
run add 23:58 다섯;                 chk quiet-note '[[ $c = 0 && $o == *"quiet off"* && $o == *"합쳐"*  ]]'
run list;                           chk quiet-list '[[ $o == *"까지 조용히"* ]]'
o=$("$R" json 2>/dev/null | python3 -c "import json,sys;print(json.load(sys.stdin)['quiet_until'])"); chk quiet-json '[[ $o == 20*:* ]]'
run on; run quiet;                  chk quiet-cleared '[[ $o == *"꺼짐"* ]]'
run remove 23:58
# 같은 시각
run rec add 17:00 days=월;          chk same-rec '[[ $c = 0 && $o == *"합쳐"* ]]'
run rec add 17:00 days=토;          chk same-rec-other-day '[[ $c = 0 && $o != *"합쳐"* ]]'
# 같은 시각의 하루 알람은 이름으로 하나만 고른다. 이름 속의 날짜는 띄어쓰기 그대로
run add 내일 18:00 회의; run add 내일 18:00 "약, 물"
run edit 내일 18:00 name=운동;      chk one-ask '[[ $c = 1 && $o == *"회의, 약, 물"* ]]'
run edit 내일 18:00 회의 name="12월 25일 파티";  chk one-edit '[[ $c = 0 && $o == *"18:00 12월 25일 파티"* ]]'
run remind add 40 small "once=내일,18:00,약, 물"; chk one-remind '[[ $c = 0 && $o == *"약, 물: 40분"* ]]'
run remove 내일 18:00 없는것;       chk one-none '[[ $c = 1 && $o == *"18:00 없는것"* ]]'
run remove 내일 18:00 약, 물;       chk one-remove '[[ $c = 0 && $o == *"18:00 약, 물"* ]]'
run add 내일 18:00 12월 25일 준비;  run list; chk date-in-name '[[ $o == *"18:00 12월 25일 파티"* && $o == *"18:00 12월 25일 준비"* && $o != *"약, 물"* ]]'
run remove 내일 18:00;              chk one-all '[[ $c = 0 && $o == *"12월 25일 파티, 12월 25일 준비"* ]]'
# 소리와 언어
run set;                            chk sound-default '[[ $o == *"sound off"* ]]'
run set sound "$(echo "$S1" | tr A-Z a-z)";                 chk sound-set '[[ $c = 0 && $o == *"sound = "* ]]'; run set; chk sound-kept '[[ $o == *"sound $S1"* ]]'
run set sound boom;                 chk sound-bad '[[ $c = 1 && $o == *"$S2"* ]]'
run set sound mine;                 chk mine-none '[[ $c = 1 && $o == *"아직 넣은 소리가 없습니다"* ]]'
run set sound mac; run set;         chk sound-mac '[[ $o == *"sound mac"* ]]'
S="$H/내 노래 & 1.$ext"; noise "$S"; echo x > "$H/깨짐.mp3"
run set sound "$S"; run set;        chk mine '[[ $c = 0 && $o == *"sound mine (내 노래 & 1.$ext)"* ]] && cmp -s "$S" "$D/sound/내 노래 & 1.$ext"'
run set sound "$H/깨짐.mp3";        chk mine-bad '[[ $c = 1 && $o == *"깨짐.mp3: 소리로 틀 수 없는"* && -f "$D/sound/내 노래 & 1.$ext" ]]'
run set sound "$H/없음.mp3";        chk mine-gone '[[ $c = 1 && $o == *"읽지 못했습니다"* ]]'
cp "$S3" "$H/a.${S3##*.}"; (cd "$H" && "$R" set sound "a.${S3##*.}" >/dev/null 2>&1); rm "$S" "$H/a.${S3##*.}"; o=$(ls "$D/sound"); chk mine-next '[[ $o == a.${S3##*.} ]]'   # 하나만 두고, 원본을 지워도 남는다
run set sound $S2; run set sound mine; run set; chk mine-again '[[ $o == *"sound mine (a.${S3##*.})"* ]]'; run set sound off
run set repeat on;                  chk repeat '[[ $c = 0 ]]'; run set news on; chk news '[[ $c = 0 ]]'; run set; chk repeat-kept '[[ $o == *"repeat on"*"news on"* ]]'; run set news off; run set repeat off; run set; chk repeat-off '[[ $o == *"repeat off"*"news off"* ]]'
run set banner on;                  chk banner '[[ $c = 0 && $o == *"$ASK"* ]]'; run set; chk banner-kept '[[ $o == *"banner on"* ]]'; run set banner off; chk banner-off '[[ $c = 0 && $o != *"$ASK"* ]]'
run lang zh-Hant; run list;         chk zh-hant '[[ $o == *"單次提醒"* || $o == *"提醒"* ]]'; run lang ko
# 상태 전부
o=$("$R" json 2>/dev/null | python3 -c "import json,sys;d=json.load(sys.stdin);print(d['app_running'],d['settings']['look']['who'],d['ai'],d['next'][0]['time'],d['open_at_login'])"); chk json '[[ $o == "False bear {'"'claude': False, 'codex': False, 'command': False"'} "*" False" ]]'
run add 내일 12:10 점심;            chk not-running '[[ $c = 0 && $o == *"꺼져 있어"* ]]'
run rec add 06:10 name=이름 시험;       run rec edit 이름 시험 days=월 name=새 이름; chk rec-by-name '[[ $c = 0 && $o == *"06:10 새 이름 [월]"* ]]'
run remind set 15 small 3 center 'rec=새 이름'; chk remind-set '[[ $c = 0 && $o == *"15분 전 작은 카드 · 3분 전 마지막 카드"* && $o != *"10분"* ]]'
run remind set 3 center 15;         chk remind-set-odd '[[ $c = 1 && $o == *"사용법"* ]]'
run remind set 3 center 2 small;    chk remind-set-order '[[ $c = 1 && $o != *"사용법"* ]]'
# 매주 알람 하나만 건너뛰기
w=$(date +%u); MON=$(day $(((8-w)%7+7)) +%F); TUE=$(day $(((9-w)%7+7)) +%F)
run rec skip 새 이름 $MON;           chk rec-skip '[[ $c = 0 && $o == *"새 이름 [월]"*"$MON 건너뜀"* ]]'
run rec skip 새 이름 $TUE;           chk rec-skip-day '[[ $c = 1 && $o == *"$TUE(화)"*"울리는 요일: 월"* ]]'
run rec skip 새 이름 2020-01-06;     chk rec-skip-past '[[ $c = 1 && $o == *"지난 날짜"* ]]'
run rec skip 새 이름;                chk rec-skip-none '[[ $c = 1 && $o == *"사용법"* ]]'
run rec skip 12/25;                 chk rec-skip-who '[[ $c = 1 && $o == *"사용법"* ]]'
run rec edit 새 이름 time=06:20;     chk rec-skip-kept '[[ $o == *"$MON 건너뜀"* ]]'
o=$("$R" json 2>/dev/null | python3 -c "import json,sys;print([r.get('skip') for r in json.load(sys.stdin)['settings']['recurring'] if r['name']=='새 이름'])"); chk rec-skip-json '[[ $o == "[['"'"'$MON'"'"']]" ]]'
run rec unskip 새 이름 $TUE;         chk rec-unskip-none '[[ $c = 1 && $o == *"$TUE"* ]]'
run rec unskip 새 이름 $MON;         chk rec-unskip '[[ $c = 0 && $o != *"건너뜀"* ]]'
run rec off 새 이름;                 chk rec-off-name '[[ $c = 0 && $o == *"새 이름"* ]]'
run rec rm 새 이름;                  chk rec-rm-name '[[ $c = 0 ]]'; run rec rm 새 이름; chk rec-rm-gone '[[ $c = 1 && $o == *"맞는 매주 알람이 없습니다"* ]]'
# 앱이 켜져 있는 것처럼 보여도 답이 없으면 띄웠다고 하지 않는다 (샌드박스 안에서는 신호가 버려진다)
lock "$D/.lock"
run show small;                     chk show-unheard '[[ $c = 1 && $o == *"답하지 않아"* ]]'; unlock
run show small;                     chk show-off '[[ $c = 1 && $o == *"꺼져 있어"* ]]'
run show settings nope;             chk show-pane '[[ $c = 1 && $o == *"사용법"* ]]'
run card fold;                      chk card-off '[[ $c = 1 && $o == *"꺼져 있어"* ]]'; run card snooze; chk snooze-off '[[ $c = 1 && $o == *"꺼져 있어"* ]]'
run card;                           chk card-bad '[[ $c = 1 && $o == *"사용법"* ]]'
run quit;                           chk quit-off '[[ $c = 0 && $o == *"다이냐믹이 꺼져"*"dynyamic start"* ]]'
run uninstall;                      chk uninstall-off '[[ $c = 1 && -f "$D/settings.json" ]]'
run show nope;                      chk show-bad '[[ $c = 1 && $o == *"사용법"* ]]'
o=$("$R" json 2>/dev/null | python3 -c "import json,sys;print(json.load(sys.stdin)['weekday'])"); chk json-weekday '[[ $o == "$(LC_ALL=C date +%a | tr A-Z a-z)" ]]'
run version;                        chk version '[[ $o == "$(sed -n "s/^version=\([0-9.]*\).*/\1/p" build.sh)" ]]'
# 새 버전: 맞지 않으면 앱을 그대로 두고, 맞으면 그 자리에서 바꾼다
V=$o; run update;                   chk up-net '[[ $c = 1 && $o == *"확인하지 못했습니다"* ]]'
feed "$V"; run update;              chk up-same '[[ $c = 0 && $o == "최신 버전(${V})입니다" ]]'; feed 0.9.9; run update now; chk up-older '[[ $c = 0 && $o == "최신 버전("*")입니다" ]]'
mkdir "$H/old" "$H/new"; A="$H/old/$APP"; N="$H/new/$APP"; copy "$A"; copy "$N"
up() { o=$("$A/$CLI" update "$@" 2>&1); c=$?; now=$("$A/$CLI" version); }
pack() { [ "${1:-}" = raw ] || seal; rm -f "$H/up.zip"; zip_up; feed 99.0.0 "$(shasum -a 256 "$H/up.zip" | cut -d" " -f1)"; }
pack; up now;                       chk up-label '[[ $c = 1 && $now = "$V" ]]'   # 적힌 버전과 속의 버전이 다르다
put version 99.0.0; unseal; pack raw; up now; chk up-seal '[[ $c = 1 && $now = "$V" ]]'   # 서명한 뒤에 고친 앱(윈도우: 파일이 빠진 앱)
pack; up;                           chk up-found '[[ $c = 0 && $o == *"새 버전(99.0.0)이 나왔습니다"* && $now = "$V" ]]'
feed 99.0.0; up now;                chk up-nodigest '[[ $c = 1 && $now = "$V" ]]'; feed 99.0.0 "$(printf 0%.0s {1..64})"; up now; chk up-digest '[[ $c = 1 && $o == *"바꾸지 않았습니다"* && $now = "$V" ]]'
put os 98.0; pack; up now; chk up-os '[[ $c = 1 && $o == *" 98.0 이상"* && $now = "$V" ]]'; put os "$OS"
put id other; pack; up now; chk up-other '[[ $c = 1 && $now = "$V" ]]'; put id studio.highsoul.dynyamic
# 새 앱이 지금 알람을 다르게 읽거나 켜지지 않으면 바꾸지 않는다. bad: 명령마다 다르게 구는 가짜 실행 파일을 넣는다
X="$N/$RUN"; k=$(shasum "$D/settings.json"); G="$H/good/$APP"; mkdir "$H/good"; mv "$N" "$G"; copy "$N"; put version 99.0.0
bad() { fake "$1" "$X"; pack; up now; }
same='$c = 1 && $o == *"바꾸지 않았습니다"* && $now = "$V" && "$(shasum "$D/settings.json")" = "$k" && "$(ls "$H/old")" = $APP'
bad 'puts("{\"today\":[],\"settings\":{\"overdue\":10}}"); return 0;'; chk up-forgets "[[ $same ]]"
bad 'return 1;';                        chk up-dumb "[[ $same ]]"
bad '';                                 chk up-reads '[[ $c = 0 && $now = 99.0.0 ]]'
fresh() { rm -rf "$A"; copy "$A"; }
# 알람은 그대로인데 이름 없는 알람의 기본 이름이 바뀌었거나 소품이 없어진 새 버전은 받아들인다
fresh; "$R" rec add 매일 23:58 >/dev/null 2>&1; k=$(shasum "$D/settings.json")
cat > "$H/odd.py" <<END
import json, subprocess
d = json.loads(subprocess.check_output(["$G/$RUN", "json"]))
for r in d["today"]: r["name"] = "새 이름"
d["settings"]["look"]["who"] = "gone"; d["settings"]["sound"] = "gone"
print(json.dumps(d))
END
bad "RUN(\"$(py)\", \"python3\", \"-I\", \"$H/odd.py\", (char *)0);"; chk up-rewords '[[ $c = 0 && $now = 99.0.0 ]]'
fresh; bad ''; fresh; lock "$D/.update"
up now; chk up-twice '[[ $c = 1 && $o == *"지금 업데이트하고 있습니다"* && $now = "$V" ]]'; unlock   # 다른 업데이트가 돌고 있으면 시작하지 않는다
fresh; cp "$G/$RUN" "$X"
k=$(shasum "$D/settings.json"); pack; up now; chk up-now '[[ $c = 0 && $o == "새 버전(99.0.0)으로 업데이트했습니다" && $now = 99.0.0 && "$(ls "$H/old")" = $APP && "$(shasum "$D/settings.json")" = "$k" && "$(ls "$D/backup" | xargs)" = "settings.json today.json" ]] && cmp -s "$D/settings.json" "$D/backup/settings.json" && sealed "$A"'
feed "$V"
# AI 안내문이 앱의 모든 기능을 다루는가
H2=$H/skill; mkdir "$H2"; o=$(DYNYAMIC_HOME=$H2 python3 -I Tests/skill.py "$R" "$GUIDE" 2>&1); chk skill-covers '[[ -z $o ]]'
# AI 연결: 넣기, 빼기, 남의 파일은 건드리지 않기
run ai add claude;                  chk ai-claude '[[ $c = 0 ]] && grep -qF "allowed-tools: $ALLOW" "$H/.claude/skills/dynyamic/SKILL.md" && ! grep -q "{cmd}" "$H/.claude/skills/dynyamic/SKILL.md"'
if [ ! $win ]; then
mkdir "$H/my apps"; cp -R build/Dynyamic.app "$H/my apps/"; "$H/my apps/Dynyamic.app/Contents/MacOS/dynyamic" ai add claude >/dev/null 2>&1
q="'"; o=$(grep "^allowed-tools" "$H/.claude/skills/dynyamic/SKILL.md"); chk ai-space '[[ $o == "allowed-tools: Bash($q"*"/my apps/Dynyamic.app/Contents/MacOS/dynyamic$q *)" ]]'; run ai add claude
fi
chk ai-keep '[[ "$(tail -2 "$H/.claude/skills/dynyamic/SKILL.md" | head -1)" == *"delete the next line"* ]]'
K="$H/.claude/skills/dynyamic/SKILL.md"; cp "$K" "$H/k"; echo "<!-- Dynyamic이 만든 파일 -->" > "$K"
run ai;                             chk ai-old '[[ $c = 0 && $o == *"claude: 업데이트 필요"*"(ai add claude)"* ]]'
run ai add claude;                  chk ai-renew '[[ $o == *"claude: 연결됨"* ]] && cmp -s "$K" "$H/k"'
run ai add codex;                   chk ai-codex '[[ -f "$H/.agents/skills/dynyamic/SKILL.md" ]]'
run ai add command;                 chk ai-command 'command_ok'
run ai rm claude;                   chk ai-rm '[[ $c = 0 && ! -e "$H/.claude/skills/dynyamic" && -d "$H/.claude/skills" ]]'
mkdir -p "$H/.claude/skills/dynyamic"; echo mine > "$H/.claude/skills/dynyamic/SKILL.md"
run ai add claude;                  chk ai-foreign '[[ $c = 1 && "$(cat "$H/.claude/skills/dynyamic/SKILL.md")" = mine ]]'
run ai rm claude;                   chk ai-foreign-rm '[[ $c = 1 && -f "$H/.claude/skills/dynyamic/SKILL.md" ]]'
run ai prompt;                      chk ai-prompt '[[ $o == *"$W ai guide"* ]]'
if [ ! $win ]; then
# 투때(TOODDAE)가 넘긴 할 일: 보이고 울리지만 고치는 곳은 투때다. 끝내고 되돌린 것은 답 파일로 돌려준다
T2=$(day 2 +%F); T0=$(date +%F); A="$D/tooddae-done.json"; J="$D/tooddae.json"
item() { echo "{\"id\":\"$2 $3 $4\",\"date\":\"$2\",\"time\":\"$3\",\"name\":\"$4\"$5}"; }
echo "{\"v\":1,\"at\":\"$(date -u -v-1M +%FT%T.000Z)\",\"items\":[$(item - "$T2" 15:00 치과 ',"lead":15'),$(item - "$T2" 16:00 산책 ''),$(item - "$T0" 23:59 일기 '')]}" > "$J"; cp "$J" "$H/j"
ans() { plutil -extract "$1" raw -o - "$A" 2>/dev/null; }
run list;                           chk link-list '[[ $o == *"TOODDAE에서 온 알람:"*"$T0 23:59 일기"*"$T2 15:00 치과"*"$T2 16:00 산책"* ]]'
run json;                           chk link-json '[[ "$(plutil -extract from_tooddae.1.name raw -o - - <<< "$o")" = 치과 && "$(plutil -extract from_tooddae.1.done raw -o - - <<< "$o")" = false ]]'
run remove "$T2" 15:00;             chk link-remove '[[ $c = 1 && $o == *"TOODDAE에서 온 알람"*"$T2 15:00 치과"* ]]'
run edit "$T2" 15:00 time=15:30;    chk link-edit '[[ $c = 1 && $o == *"TOODDAE에서 온 알람"* ]]'
run remind add 30 small once="$T2 15:00"; chk link-remind '[[ $c = 1 && $o == *"TOODDAE에서 온 알람"* ]]'
run rec rm 산책;                    chk link-rec '[[ $c = 1 && $o == *"TOODDAE에서 온 알람"*"$T2 16:00 산책"* ]]'
run remove "$T2" 15:10;             chk link-none '[[ $c = 1 && $o == *"그런 하루 알람이 없습니다"* ]]'
chk link-quiet '[[ ! -e "$A" ]]'
run done 23:59;                     chk link-done '[[ $c = 0 && "$(ans done.0.id)" = "$T0 23:59 일기" && "$(ans done.0.done)" = true ]]'
run list;                           chk link-done-tag '[[ $o == *"$T0 23:59 일기  (완료)"* || $o == *"$T0 23:59 일기  완료"* ]]'
run undo 23:59;                     chk link-undo '[[ $c = 0 && "$(ans done.0.done)" = false ]]'
run list;                           chk link-undone '[[ $o != *"일기  "* ]]'
run set tooddae off;                chk link-off '[[ $c = 0 ]]'; run list; chk link-off-list '[[ $o != *"치과"* && $o != *"TOODDAE"* ]]'
run json;                           chk link-off-json '[[ $o == *"\"from_tooddae\" : null"* ]]'
run set;                            chk link-off-set '[[ $o == *"tooddae off"* ]]'
run set tooddae on; run list;       chk link-on '[[ $o == *"$T2 15:00 치과"* ]]'
chk link-theirs 'cmp -s "$J" "$H/j"'; rm "$J" "$A"
fi
run ai guide;                       chk ai-guide '[[ $c = 0 && $o == "# Dynyamic"* && $o == *"$W json"* && $o != *"{cmd}"* && $o != *"allowed-tools"* && $o != *"load this skill"* ]]'
run login on;                       chk login-on  'login_ok'
run login off;                      chk login-off '! login_ok'
python3 - "$D/settings.json" <<'P'; rc=$?; chk file '[[ $rc = 0 ]]'
import json,sys;d=json.load(open(sys.argv[1]));sys.exit('small' in d or 'reminders' not in d)
P
echo "cli tests: $((n-ng)) of $n passed"; [ $ng = 0 ]
