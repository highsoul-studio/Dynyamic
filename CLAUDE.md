# 다이냐믹(Dynyamic) 개발 메모

맥 노치에서 열리는 알람 앱. 메뉴 막대 앱 하나가 창이자 명령이다. 답과 주석은 한국어, 화면 문구는 다섯 언어(en·ko·ja·zh·zh-Hant).

## 구조
- `Sources/Core.swift`: 설정·상태 파일, 알람 규칙, 날짜와 명령 해석. 화면 없이 시험된다(`Tests/main.swift`).
- `Sources/Env.swift`: 경로, 문구, 로그인 자동 실행, AI 연결(파일을 놓고 지우는 것), 사용자가 넣은 소리(`OwnSound`).
- `Sources/Update.swift`: 새 버전을 찾고 받아 앱을 바꾸는 것. 인터넷에 나가는 코드는 여기에만 둔다. `Sources/Banner.swift`: macOS 알림.
- `Sources/main.swift`: 명령(`runCLI`)과 앱(`AlarmApp`). 묶음 안의 실행 파일을 인자 없이 부르면 앱, 그 밖에는 명령.
- 맥과 윈도우가 함께 쓰는 몸은 `Core`·`Env`·`Update`·`SettingsView`·`main`이고 여기에는 AppKit을 넣지 않는다. 맥에만 있는 것은 `Sources/Mac.swift`(앱 없이도 쓰는 것: 경로·자물쇠·로그인·바로가기·앱 바꾸기·설정 창의 겉), `Sources/MacApp.swift`(메뉴 막대·신호·켜고 끄기), `Island`, `Banner`. 윈도우의 같은 이름은 `win/*.swift`에 있고, 윈도우 API는 `win/host.cpp` 한 파일에만 둔다. 한쪽에 이름을 더하면 다른 쪽에도 만든다.
- `Sources/Island.swift`: 노치에 붙는 창과 `web/alarm.html`. `Sources/SettingsView.swift`: 설정 창. 화면은 `web/settings.html` 한 장이고, 앱은 값을 넘기고(`set`) 시킨 일(`run`)만 한다. 색과 크기, 문장 배치는 모두 그 파일에서 고친다.
- `web/cast.js` 캐릭터 설계표 → `web/play.js` 장면별 연기 → `web/draw.js` 붓(초당 12장) · `web/bg.js` 배경.
- `web/strings.json`: 문구는 여기 한 곳. 다섯 언어의 키가 같아야 한다(시험이 본다). 앱 이름은 언어마다 `app` 한 줄이고 다른 문구는 `{app}`으로 부른다. 문구에 이름을 직접 적지 않는다.
- `assets/AppIcon.icon`: 아이콘 원본. 고치면 `tools/icon.sh`로 `Assets.car`(macOS 26부터)와 `AppIcon.icns`(그 전)를 다시 만들어 함께 커밋한다. `docs/logo*.svg`는 README의 글자 로고(네 언어 모두 영문 하나만 쓴다), 메뉴 막대 그림은 `Island.swift`의 `menuMark`.
- `skill/SKILL.md`: AI에게 넣는 안내문의 원본. `{cmd}`는 연결할 때 실제 경로로 바뀐다. 영어로 쓴다(한국어로 쓰면 다른 언어 사용자의 알람 이름을 번역해 넣었다).
  - AI가 읽는 글은 이것 하나다. 스킬이 없는 AI에는 「안내문 복사」(`ai_prompt`)가 `ai guide`를 읽으라고 시키고, `ai guide`는 같은 파일을 보여 준다. 규칙을 다른 곳에 또 적지 않는다.
  - 스킬이 주는 명령 허락은 사용자가 다음 말을 하면 끝난다(Claude Code). 그래서 맨 위에 「말마다 스킬을 다시 불러라」가 있다. 옮기거나 다른 항목에 섞으면 지키지 않는다.
  - 같은 일을 두 곳에 다르게 적지 않는다. 할 수 있는 일은 표에, 못 하는 일은 「What the app cannot do」에 한 번만.

## 지킬 것
- `swiftc -O`를 쓰지 않는다(맞는 비교가 틀리게 나온 적이 있다).
- 설정은 `store.updateSettings`로만 고친다. 창과 명령이 동시에 써도 서로 지우지 않게 하는 잠금이 거기 있다.
- 시험할 때는 `DYNYAMIC_HOME=<임시 폴더>`로 홈을 통째로 바꾼다. 실제 홈에서 시험하지 않는다.
- 앱에서 누를 수 있는 것은 모두 명령으로도 된다. 앱에 새 동작을 더하면 `Tests/skill.py`의 `acts` 표에서 멈춘다. 명령과 안내문을 만들고 표에 적는다. 화면이 있어야 하는 일은 명령이 신호를 보내고 앱의 `obey`가 한 뒤 「했다/못 한다」를 답한다.
- 인터넷에는 새 버전을 확인하거나 받을 때만 나간다. 저절로 나가는 것은 `news`를 켠 사람의 하루 한 번 확인뿐이다(처음에는 꺼져 있고 앱을 처음 열 때 묻는다. 2026-12-25 대표님 결정). 다른 것을 더하려면 대표님께 먼저 여쭌다(README, 설정 창, 소개 글이 모두 이렇게 약속한다). 업데이트를 시험할 때는 `DYNYAMIC_FEED=file://…/feed.json`으로 가짜 릴리스를 보게 한다.
- 받은 앱은 SHA-256(릴리스의 `digest`), 앱 id, 버전, macOS, 서명을 모두 본 뒤에만 바꾼다. zip 이름은 `Dynyamic-<버전>.zip`, 태그는 `v<버전>`이어야 앱이 찾는다.
- 앱을 바꾸는 길은 하나다. 설정 창의 버튼도 `update now`를 따로 돌린다. 새 앱이 자료의 복사본을 읽어 보고(`rehearse`) → 옛 앱과 자료를 챙기고(`keep`) → 바꾸고 → 새 앱이 `up` 신호를 보내지 않으면 되돌린다. 켜질 때 `up`을 보내는 자리를 옮기거나 없애면 모든 업데이트가 되돌아간다.
  - 새 버전이 똑같이 읽어야 하는 것은 알람뿐이다(`Alarms`). 꾸밈이나 화면 문구까지 견주게 하면, 소품 하나를 뺀 다음 버전으로는 아무도 업데이트하지 못한다. 견주는 것은 이미 나간 옛 버전이라 나중에 고칠 수도 없다.
  - 되돌릴 때 파일은 새 앱이 읽을 수 없게 했거나 알람을 지웠을 때만 덮어쓴다. 바꾸는 사이에 사용자가 넣은 알람은 남긴다. 버튼과 명령이 함께 바꾸지 않게 `.update`를 잠근다.
- `settings.json`은 키를 더하기만 한다. 있는 키의 이름이나 형식을 바꾸면 옛 버전으로 되돌아갔을 때 알람을 읽지 못한다.
- `settings.json`에 `news`가 없으면 아직 묻지 않은 것이라 앱이 설정 창을 열어 묻는다. 앱을 켜는 시험은 빈 홈에 `"news": false`를 먼저 넣는다.
- TOODDAE(투때)와는 우리 자료 폴더의 두 파일로만 주고받는다. `tooddae.json`은 투때만 쓰고(앞으로 2주의 할 일), `tooddae-done.json`은 우리만 쓴다(읽은 목록의 `at`인 `seen`, 스위치 `on`, 완료와 되돌리기 `done`). 모양을 바꾸려면 두 앱을 함께 고친다. 이미 나간 투때가 옛 모양을 읽고 쓰니 키는 더하기만 한다.
  - 투때는 `seen`이 자기가 쓴 목록의 `at`과 같을 때만 자기 화면의 알림을 쉰다. 그래서 `seen`과 `on`은 떠 있는 앱만 쓴다. 명령이 쓰면 앱이 꺼져 있어도 울리는 줄 알고 둘 다 조용해진다.
  - 투때에서 온 것은 `settings.json`에 넣지 않는다(`Settings.linked`는 읽을 때만 채운다). 넣으면 투때에서 지운 할 일이 계속 울린다. 고치고 지우는 것은 투때에서만 한다.
- 매주 알람이 그날 울리는지는 `Recurring.rings` 하나로만 본다(요일·꺼 둠·건너뛰는 날).
- 명령을 더하거나 바꾸면 `strings.json`의 `cli_usage`(다섯 언어)와 `skill/SKILL.md`를 함께 고친다. 앱에 기능을 더했는데 명령이 없거나 앱이 못 하는 일이면 `SKILL.md`의 「What the app cannot do」에 적는다. 빠진 명령·설정·소리·캐릭터와 통하지 않는 예시는 `Tests/skill.py`(`Tests/cli.sh`가 부른다)가 잡는다.
- 차림(색·소품·배경)은 캐릭터마다 따로 기억한다(`Look.each`). 한 캐릭터에서 고른 것이 다른 캐릭터로 넘어가면 안 된다. 명령에서 `who=`는 화면에 나올 캐릭터를 바꾸고, `dress=`는 나올 캐릭터를 그대로 둔 채 하나·여럿·모두(`all`)를 꾸민다.
- 설정 창을 고치면 `Tests/settings.sh`를 돌린다. 진짜 창을 보이지 않게 띄워 눌러 보고, 다섯 언어 × 보통 창·가장 작은 창에서 넘침·겹침·작은 글씨·흐린 글씨를 잡는다. 그림은 `build/shots/set-*`에 남으니 눈으로도 본다.
- 설정 창에는 macOS와 브라우저의 기본 부품(`<select>`, `<input type=date>`, `NSAlert`, 오른쪽 단추 메뉴)을 쓰지 않는다. 목록은 `sel`, 달력은 `pick`, 확인 창은 `POPS.bye`처럼 `POPS`에 더한다. 시험이 `NATIVE`로 잡는다. 메뉴 막대의 메뉴만 macOS 것이다.
- AI 연결 파일은 앱을 켤 때 새로 쓴다(`AI.refresh`). 연결됐는지는 있고 없음이 아니라 내용으로 본다(`AI.state`: on·old·off). old면 「업데이트 필요」가 나온다.
- 카드나 신호(`obey`)를 고치면 `Tests/app.sh`를 돌린다. 빈 임시 홈에서 앱을 정말 켜고 명령으로 다룬다(노치에 카드가 몇 초 뜬다). `window`를 붙이면 설정 창과 삭제 확인 창까지 앞으로 띄우니 사용자가 쓰지 않을 때만 붙인다.
- 앱은 명령줄 도구만으로 빌드돼야 한다. SwiftUI처럼 Xcode 본체가 있어야 하는 것을 다시 넣지 않는다.
- `show`는 앱의 대답(`showNote("got")`)을 받아야 성공이라고 말한다. Codex의 샌드박스는 앱에 보내는 신호를 소리 없이 버린다.
- 우리가 만들지 않은 파일은 덮어쓰거나 지우지 않는다(`AI.mark`).

- 이름: 한국어 다이냐믹, 일본어 ダイニャミック, 그 밖과 파일·명령·저장소는 Dynyamic(`dynyamic`). 이름과 소개 제목에 Dynamic Island, MacBook 같은 Apple 상표를 넣지 않고 「다이냐믹 아일랜드」 「고양이 알람」이라고 쓰지 않는다. 까닭은 `docs/design.md`.
- 화면과 문서의 낱말: 사용자가 정하는 것은 「알람」, 화면에 뜨는 것은 「카드」(작은·큰·마지막). 「알림」은 쓰지 않는다. macOS의 기능을 가리킬 때만 「macOS 알림」 「알림 센터」라고 쓴다.
- 알람 시각은 `minute`(2001-01-01부터 센 분)이다. 하루 안의 분으로 되돌려 비교하지 않는다. 날 수는 `dayStart`로만 센다(`Calendar.ordinality`는 시간대를 무시한다).
- 그림은 초당 12장만 그린다. `play.js`의 되풀이는 다음 장까지 `setTimeout`으로 자다가 화면 신호를 한 번만 받는다. 신호를 늘 받으면(`requestAnimationFrame`만 이어 부르면) 그리지 않는 동안에도 전력을 두 배로 쓴다.
- 1초마다 도는 `tick`과 그 안에서 부르는 것에는 `DateFormatter`처럼 만드는 데 오래 걸리는 것을 두지 않는다. 그림이나 되풀이를 고쳤으면 `tools/bench.sh`로 앞뒤의 명령 수(Minst/s)를 견준다.
- 카드의 글에는 줄 높이를 꼭 정한다(`normal`로 두면 글꼴에 따라 달라져 버튼에 닿는다). 글꼴은 언어마다 고딕체 하나만 쓴다. 간격과 한 글자만 떨어지는 줄은 `tools/cap.sh`가 잡는다.
- 노치 카드에서 캐릭터를 누르면 `play.js`의 `PET`에서 하나를 골라 연기한다. 이름이 캐릭터와 같은 것은 그 캐릭터만 한다. 새 캐릭터에는 하나를 꼭 만들어 준다(`tools/cap.sh pets`로 본다).
- README는 `README.md`(영어)와 `readme/README.ko·ja·zh.md`를 함께 고친다. 말투는 조금 귀엽고 다정하게 쓴다(「세 단계로 나눠서 알려줘요!」, 한국어는 해요체). 설치·안전·라이선스는 뜻이 흐려지지 않게 또렷하게 쓴다. 버튼 이름은 앱의 것을 그대로 옮긴다. 첫 그림도 언어마다 따로다(`docs/cards-en·ko·ja·zh.png`). 카드의 모양이나 문구를 고쳤으면 `tools/cap.sh cards`로 네 장을 다시 만들어 눈으로 본다.
  - 순서(2027-01-02 대표님 결정): 로고 → 쓸 수 있는 컴퓨터 그림(`docs/mac.svg`·`docs/windows.svg`) → AI에게 설치를 맡기는 글 → 직접 내려받기 → 어떤 앱인지 → 쓰는 법 → 그 밖. AI에게 줄 글은 접어 두지 않고 그대로 보여 준다.
  - 어떤 기능이고 어떻게 쓰는지만 적는다. 캐릭터마다 무슨 행동을 하는지 같은 설명은 넣지 않는다. 홈페이지의 다이냐믹 소개도 같다.
  - Mac과 Windows 그림은 우리가 그린 컴퓨터다. Apple과 Microsoft의 로고는 허락 없이 쓸 수 없어 이름만 글자로 적고, 맨 아래에 상표 안내 한 줄을 둔다.
  - 움직이는 그림은 `docs/play/*.webp`이고 `tools/pics.sh [이름,이름]`이 앱의 붓으로 그려 만든다(ffmpeg의 libwebp가 있어야 한다). 글자가 든 `small·large·final·peek`는 언어마다 따로, 나머지는 함께 쓴다. 캐릭터의 생김새나 연기, 카드를 고쳤으면 다시 만들어 눈으로 본다.
  - 그림이 든 표는 칸 너비를 비율(`width="38%"`)로 쓴다. 픽셀로 쓰면 휴대폰에서 글이 한두 글자씩 끊긴다.

## 윈도우판
- 빌드는 윈도우에서 `win/build.ps1`(`-Arch arm64|x64`, `-Release`면 업데이트용 zip과 설치 파일까지). 화면·문구·안내문은 따로 두지 않고 `win/words.py`가 맥의 것을 바꿔 만든다. 바꿀 문구를 찾지 못하거나 맥 낱말이 남으면 멈추니, `web/`·`strings.json`·`SKILL.md`를 고친 뒤에는 이것부터 돌린다.
- 시험은 윈도우에서 `python Tests/win.py <앱 폴더> <그림 폴더> [부분]`(진짜 창을 진짜 마우스로 누른다. `setup`은 설치 파일로 깔고 지우며, 이미 깔려 있으면 돌지 않는다)과 Git Bash의 `Tests/cli.sh`. 관리자 권한 창이 앞에 있으면 시험의 마우스가 먹지 않는다. 함께 쓰는 `Sources`를 고쳤으면 맥의 `Tests/settings.sh`와 `Tests/app.sh`도 돌린다.
- 맥에만 있는 기능은 투때 연결이다(`linkable`).
- `resources/app.json`의 열쇠와 뜻은 바꾸지 않는다. 이미 나간 옛 버전이 새 버전의 이 파일을 읽고 파일을 바꾼다.
- 설정 창은 `host_cloak`으로 가린 채 먼저 그리고, 그려진 뒤에 보인다. 바로 띄우면 하얀 창이 잠깐 나온다.
- Swift가 윈도우에서 다른 것: `TimeZone.current`는 늘 GMT(`host_zone`), `Locale.preferredLanguages`는 늘 영어(`host_languages`), `fileExists`는 다른 프로그램이 쥔 파일을 없다고 한다(`host_locked`), `JSONSerialization`은 `CGFloat`에서 멈춘다(`Double`로), `URLSession`은 `file://`을 못 연다, 바로가기(symlink)는 관리자만 만든다.
- PowerShell을 `DETACHED_PROCESS`로 켜면 아무것도 하지 않고 성공이라고 한다. `CREATE_NO_WINDOW`를 쓴다(이 때문에 「지우기」가 파일을 남겼다).
- 링크와 `ms-settings:`는 `Win.swift`의 `launch`로만 연다. 윈도우는 창이 뜰 때까지 부른 쪽을 몇 초 붙잡아, 앱의 본 줄기에서 부르면 앱이 굳고 명령은 「앱이 답하지 않아」라고 한다.
- 메뉴나 창 끌기가 도는 동안(`Beat`)에는 `RunLoop`을 돌리지 않는다. 윈도우의 Swift `RunLoop`은 창 메시지를 직접 꺼내 가서 메뉴를 누른 것이 가끔 사라진다. 그동안의 알람은 `tick()`을 바로 불러 확인한다.
- Microsoft Store에는 내지 않는다(2027-01-01 대표님 결정). 윈도우도 맥처럼 GitHub 릴리스에서만 받는다. 낼 때는 `-Store` 없이 묶는다. 아래는 이미 만들어 둔 Store판의 메모이고, 다시 내기로 할 때만 본다.
- Microsoft Store판은 같은 앱이고 `win/build.ps1 -Release -Store`가 `win/store/AppxManifest.xml`로 묶는다. 업데이트는 Store가 하므로 Store판에서는 `selfUpdate`가 꺼지고, 새 버전 확인과 `set news`가 없고, `update`는 Store로 안내한다. 시험할 때는 `DYNYAMIC_STORE=1`로 켠다(`Tests/win.py`의 `store`). 묶음 자체는 `Tests/win.py`의 `package`가 이 윈도우에 등록해 본다(개발자 모드가 필요해 인자를 줄 때만 돈다).
  - 로그인할 때 켜기는 레지스트리 대신 묶음의 시작 작업(`host_startup`)을 쓴다. 매니페스트의 `TaskId`와 이름이 같아야 한다. 매니페스트의 `Application`은 하나로 둔다. 명령을 둘째 `Application`으로 나누면 명령과 `start`로 켠 앱에서는 시작 작업이 보이지 않는다.
  - 이름과 만든 곳은 Partner Center가 주는 값을 `DYNYAMIC_STORE_NAME`·`DYNYAMIC_STORE_PUBLISHER`로 넣는다. 없으면 시험용 값이 들어가니 그대로 내지 않는다.
- 설치 파일은 `win/setup/setup.iss`(Inno Setup, 지금 계정에만, 관리자 권한 없이). 옆 그림은 `tools/pics.sh setup`이 만든다. 설치 화면의 글만 이 파일에 있고 앱 이름은 `strings.json`에서 온다. 끝난 뒤 앱을 켜는 줄에는 `skipifsilent`를 꼭 둔다(없으면 조용히 설치해도 앱이 켜진다). 지우기가 남긴 `unins000.exe`는 설치할 때 치운다. 남겨 두면 새것이 `unins001.exe`가 되어 앱의 「지우기」가 찾지 못한다.

## 새 버전을 낼 때
1. `build.sh`의 `version`을 올리고 `CHANGELOG.md`에 그 버전의 절을 더한다. 릴리스 글은 그 절을 그대로 쓴다.
2. `./build.sh --release` → `Tests/cli.sh` · `Tests/settings.sh` · `tools/cap.sh`(셋은 함께 돌려도 된다), 이어서 `Tests/app.sh`. 모두 통과해야 한다.
3. zip을 새 임시 폴더에 풀어 `codesign --verify --deep --strict`와 명령 몇 가지를 본다.
4. `skill/SKILL.md`나 명령을 고쳤으면 `Tests/ask.py claude 1`, `Tests/ask.py codex 1`, `PROMPT=1 Tests/ask.py claude 1`을 돌린다(한 번에 1~2분, 본인 구독을 쓴다). 여러 부분으로 된 지시와 이어지는 말까지 새 임시 홈에서 시키고 저장된 결과를 채점한다. 틀린 것은 log.txt를 읽어 안내문 탓인지 가리고, 고친 뒤 그 지시를 서너 번 되풀이한다. 새 기능에는 쓰는 사람이 할 법한 지시 하나를 더한다(`u` 묶음). 답의 언어와 말투(명령어가 섞이는지)도 채점한다. Codex 무료 등급은 한도가 작으니 관련된 시나리오만 고른다.

## 캐릭터·소품·배경 더하기
1. 캐릭터는 `cast.js`의 `CAST`, 공통 소품은 `ITEMS`, 전용 소품은 그 캐릭터의 `own`(다섯 가지 이상, 시험이 본다), 그리기는 `draw.js`, 배경은 `bg.js`의 `BG`(색)와 `back`·`front`(그림).
2. 같은 이름을 `Core.swift`의 `characters`·`commonItems`·`ownItems`·`backgrounds`에, 표시 이름(`c_` 이름·`k_` 종·`coat_`·`i_`·`b_`)을 `strings.json`에 넣는다.
3. `./build.sh`가 빠진 것을 잡는다. `tools/cap.sh`로 찍어 눈으로 본다.

그림 원칙: 선 굵기는 한 가지, 얼굴은 낮고 넓게, 표정은 눈과 입 두 곳만 바꾼다. 글이 놓이는 쪽에는 잔 그림을 두지 않는다(`bg.js`의 `see`).
