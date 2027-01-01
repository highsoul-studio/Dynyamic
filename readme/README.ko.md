<div align="center">

<h1><picture><source media="(prefers-color-scheme: dark)" srcset="../docs/logo-dark.svg"><img src="../docs/logo.svg" alt="Dynyamic" width="460"></picture></h1>

### [🇺🇸 English](../README.md) · [🇯🇵 日本語](README.ja.md) · [🇨🇳 简体中文](README.zh.md)

**노치에 사는 냥이와 친구들이 알람을 챙겨줘요!**

알람 10분 전, 5분 전, 2분 전에 화면 위에서 카드가 내려오는 무료 알람 앱이에요.

<table>
<tr>
<td align="center" width="50%"><img src="../docs/mac.svg" width="150" alt="Mac"><br><b>Mac</b><br>macOS 14 이상<br>Apple 칩, Intel</td>
<td align="center" width="50%"><img src="../docs/windows.svg" width="150" alt="Windows"><br><b>Windows</b><br>윈도우 11<br>Intel, AMD, Arm</td>
</tr>
</table>

</div>

## AI에게 설치를 맡기세요

Claude Code나 Codex처럼 내 컴퓨터에서 명령을 실행할 수 있는 AI를 쓰고 있다면, 아래 글을 복사해서 붙여 넣어주세요.

```text
내 컴퓨터에 다이냐믹(Dynyamic)을 설치해 줘.
https://github.com/highsoul-studio/Dynyamic

- 클라우드에서 돌고 있어서 내 컴퓨터의 터미널을 쓸 수 없다면 멈추고 알려 줘.
- Mac(macOS 14 이상): xcrun --find swiftc 가 되면 저장소를 새 폴더에 받아서 ./install.sh 를 실행해.
  안 되면 최신 Releases의 Dynyamic-<버전>.zip을 풀어서 Dynyamic.app을 /Applications 로 옮겨.
- 윈도우 11: 최신 Releases에서 이 PC에 맞는 설치 파일을 받아서 실행해.
  Dynyamic-<버전>-windows-<x64 또는 arm64>-setup.exe
- 받은 파일은 열기 전에 SHA-256이 GitHub에 적힌 값과 같은지 확인해. 다르면 열지 말고 알려 줘.
- 다이냐믹이 이미 있으면 새 앱으로 바꿔도 되는지 먼저 물어봐. 설정은 지우지 마.
- macOS나 윈도우가 막으면 보안 기능을 끄거나 우회하지 말고, 내가 어떤 버튼을 눌러야 하는지 알려 줘.
- 다 되면 show small 명령으로 카드가 뜨는지 확인해.
  Mac: /Applications/Dynyamic.app/Contents/MacOS/dynyamic show small
  윈도우: "%LOCALAPPDATA%\Programs\Dynyamic\dynyamic.exe" show small
- 마지막으로 너를 다이냐믹에 연결할지 물어봐. 앱이 처음 열릴 때 묻는 것은 내가 고를게.
```

화면 위에서 작은 카드가 내려오면 설치가 끝난 거예요!

## 직접 내려받기

**Mac**

1. [Releases](https://github.com/highsoul-studio/Dynyamic/releases)에서 `Dynyamic-<버전>.zip`을 받아 압축을 풀어주세요.
2. `Dynyamic.app`을 **응용 프로그램** 폴더로 옮기고 열어주세요.
3. macOS가 막으면 **시스템 설정 → 개인정보 보호 및 보안**에서 **그래도 열기**를 눌러주세요. 이 버튼은 앱을 열어본 뒤 한 시간쯤만 보여요([Apple 안내](https://support.apple.com/ko-kr/102445)).

**Windows**

1. [Releases](https://github.com/highsoul-studio/Dynyamic/releases)에서 설치 파일을 받아주세요. 대부분의 PC는 `Dynyamic-<버전>-windows-x64-setup.exe`, 스냅드래곤 같은 Arm PC는 `Dynyamic-<버전>-windows-arm64-setup.exe`예요.
2. 파일을 열고 **설치**를 눌러주세요. 'Windows의 PC 보호' 창이 나오면 **추가 정보**를 누르고 **실행**을 눌러주세요.

Apple의 공증이나 유료 인증서 서명을 받지 않은 앱이라 처음에 한 번 막힐 수 있어요. Gatekeeper와 SmartScreen은 끄지 마세요. 켜둔 채로도 열 수 있어요.

## 이런 앱이에요

<p align="center">
<img src="../docs/cards-ko.png" width="640" alt="다섯 친구의 5분 전 카드">
</p>

<table>
<tr>
<td align="center" width="33%"><img src="../docs/play/small-ko.webp" width="270" alt="작은 카드"><br><b>10분 전</b><br>작은 카드가 내려와요.</td>
<td align="center" width="33%"><img src="../docs/play/large-ko.webp" width="270" alt="큰 카드"><br><b>5분 전</b><br>큰 카드가 열려요.</td>
<td align="center" width="33%"><img src="../docs/play/final-ko.webp" width="270" alt="마지막 카드"><br><b>2분 전</b><br>마지막 카드가 떠서 버튼을 누를 때까지 기다려요.</td>
</tr>
</table>

- 카드가 뜨는 시간과 개수는 알람마다 정할 수 있어요.
- 매주 반복하는 알람과 하루만 쓰는 알람이 있어요. 쉬는 날을 정해두면 매주 알람도 그날은 쉬어요.
- 캐릭터는 고양이, 시바견, 토끼, 곰, 오리예요. 색과 소품, 배경을 골라 꾸밀 수 있어요.
- 한국어, 영어, 일본어, 중국어(간체·번체)로 쓸 수 있어요.
- 가입할 필요가 없고 정보를 모으지 않아요. 인터넷에는 GitHub에서 새 버전을 확인하거나 받을 때만 접속해요.

<p align="center">
<img src="../docs/play/dress.webp" width="820" alt="색과 소품을 바꿔 입는 다섯 친구">
</p>

## 이렇게 써요

| 하고 싶은 일 | 방법 |
|---|---|
| 알람 넣기 | 메뉴 막대에 보이는 남은 시간을 누르고 **알람 추가…** |
| 다음 알람 보기 | 노치에 마우스 올리기 |
| 5분 뒤에 다시 보기 | 마지막 카드에서 **5분 뒤 다시** |
| 잘못 누른 완료 되돌리기 | 메뉴에서 **완료 되돌리기** |
| 회의하는 동안 멈추기 | 메뉴의 **조용히**에서 1~8시간 고르기 |
| 캐릭터 바꾸고 꾸미기 | 메뉴에서 **캐릭터…** |
| 소리 켜기 | 설정 → **카드**. 내 mp3나 mp4를 끌어다 놓으면 알람 소리가 돼요. |

윈도우에서는 작업 표시줄 오른쪽 끝의 앱 아이콘이 메뉴예요. 처음에는 **^** 안에 들어 있어요. 노치가 없는 화면에서는 맨 위 가운데에 마우스를 올려주세요.

> **꼭 알아두세요.** 컴퓨터가 잠자고 있거나 앱이 꺼져 있으면 카드가 뜨지 않아요. 아침에 깨워주는 알람이나 절대 놓치면 안 되는 일에는 쓰지 말아주세요.

## AI에게 말로 부탁하기

설정 → **AI 연결**에서 Claude Code나 Codex의 **연결**을 누르면 말로 알람을 넣고 바꿀 수 있어요.

<table>
<tr>
<td align="center" valign="top" width="33%"><img src="../docs/play/ask-alarm.webp" width="230" alt=""><br>"내일 오후 3시에 치과 알람 넣어줘"</td>
<td align="center" valign="top" width="33%"><img src="../docs/play/ask-quiet.webp" width="230" alt=""><br>"두 시간만 조용히 해줘"</td>
<td align="center" valign="top" width="33%"><img src="../docs/play/ask-santa.webp" width="230" alt=""><br>"콩이한테 산타 모자 씌워줘"</td>
</tr>
</table>

터미널을 쓸 수 있는 다른 AI라면 같은 화면의 **안내문 복사**를 눌러 붙여 넣어주세요. 연결한 AI는 알람 내용을 읽을 수 있고, 읽은 내용은 그 AI를 만든 회사로 전달돼요.

## 업데이트와 지우기

- 업데이트할 때는 설정 → **일반**에서 **확인**을 누르고, 새 버전이 있으면 **업데이트**를 눌러주세요. 알람과 설정은 그대로 남아요.
- 지울 때는 설정 → **일반**에서 **다이냐믹 지우기**를 눌러주세요. AI 연결을 끊고 앱과 설정을 휴지통으로 옮겨요.

## 소스와 터미널

Mac에서는 Xcode 명령줄 도구(`xcode-select --install`)만 있으면 직접 만들어 설치할 수 있어요.

```sh
git clone https://github.com/highsoul-studio/Dynyamic.git
cd Dynyamic
./install.sh
```

윈도우에서는 Visual Studio 2022(C++ 도구), Swift 6.4, Python 3을 갖추고 `powershell -File win\build.ps1`을 실행해주세요. 앱의 구조는 [CLAUDE.md](../CLAUDE.md)에, 터미널 명령은 `dynyamic help`에 있어요.

## 문제가 생겼나요?

[Issues](https://github.com/highsoul-studio/Dynyamic/issues)에 알려주세요. 보안 문제는 저장소의 **Security → Report a vulnerability**로 보내주세요. 버전마다 달라진 점은 [CHANGELOG.md](../CHANGELOG.md)에 영어로 적혀 있어요.

## 라이선스

[Dynyamic License 1.0](../LICENSE) © 2026 HIGHSOUL STUDIO

개인도 회사도 무료로 쓸 수 있어요. 소스를 읽고 내가 쓰려고 고치는 것, 고치지 않은 앱 전체를 라이선스와 함께 무료로 나누는 것도 괜찮아요. 고친 버전이나 캐릭터, 그림을 배포하거나 앱을 팔고 빌려주려면 [먼저 허락](https://highsoulstudio.com/ko/contact/)을 받아야 해요. 소스는 공개되어 있지만 오픈소스 라이선스는 아니에요. 해석이 다를 때는 영어로 된 [LICENSE](../LICENSE) 원문을 따라요.

<sub>Mac과 macOS는 Apple Inc.의 상표이고, Windows는 Microsoft 그룹의 상표예요. 다이냐믹은 두 회사와 관계가 없어요.</sub>
