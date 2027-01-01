; 윈도우 설치 파일. build.ps1 -Release가 부른다. 관리자 권한 없이 이 사용자의 폴더에만 깐다
; 앱 안에서 업데이트하면 파일이 설치 기록과 달라진다. 그래서 지울 것을 [InstallDelete]와 [UninstallDelete]에 폴더째 적는다
[Setup]
AppId=studio.highsoul.dynyamic
AppName={cm:App}
AppVersion={#Version}
AppVerName={cm:App} {#Version}
AppPublisher=HIGHSOUL STUDIO
AppPublisherURL=https://github.com/highsoul-studio/Dynyamic
UninstallDisplayName={cm:App}
UninstallDisplayIcon={app}\DynyamicApp.exe
VersionInfoVersion={#Version}
DefaultDirName={localappdata}\Programs\Dynyamic
PrivilegesRequired=lowest
DisableWelcomePage=no
DisableReadyPage=yes
DisableDirPage=yes
DisableProgramGroupPage=yes
CloseApplications=no
MinVersion=10.0.19041
#if Arch == "arm64"
ArchitecturesAllowed=arm64
ArchitecturesInstallIn64BitMode=arm64
#else
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
#endif
SetupIconFile=..\app.ico
WizardStyle=modern dynamic
WizardImageFile=side.png
WizardSmallImageFile=top.png
Compression=lzma2/max
SolidCompression=yes
OutputDir=..\..\build
OutputBaseFilename=Dynyamic-{#Version}-windows-{#Arch}-setup

[Languages]
Name: en; MessagesFile: compiler:Default.isl
Name: ko; MessagesFile: compiler:Languages\Korean.isl
Name: ja; MessagesFile: compiler:Languages\Japanese.isl
Name: zh; MessagesFile: ChineseSimplified.isl
Name: hant; MessagesFile: ChineseTraditional.isl

; 글꼴을 정하지 않으면 한글과 한자가 옛 글꼴로 나온다
[LangOptions]
ko.DialogFontName=Malgun Gothic
ko.WelcomeFontName=Malgun Gothic
ja.DialogFontName=Yu Gothic UI
ja.WelcomeFontName=Yu Gothic UI
zh.DialogFontName=Microsoft YaHei UI
zh.WelcomeFontName=Microsoft YaHei UI
hant.DialogFontName=Microsoft JhengHei UI
hant.WelcomeFontName=Microsoft JhengHei UI

; 처음과 끝에 나오는 글. 화면 문구처럼 짧게 쓴다
[Messages]
en.WelcomeLabel1=Install [name]
en.WelcomeLabel2=A cat and friends tell you about your alarms from the top of the screen.%n%nThe app is installed for your account only, so you don't need administrator rights.
en.ClickNext=
en.FinishedHeadingLabel=[name] is installed
en.FinishedLabel=Move the mouse to the top center of the screen to see your next alarm.%n%nSettings and Quit are in the app's icon, under ^ at the right end of the taskbar.
en.ClickFinish=
ko.WelcomeLabel1=[name] 설치
ko.WelcomeLabel2=화면 위에서 고양이와 친구들이 알람을 알려 줍니다.%n%n지금 로그인한 계정에만 설치하므로 관리자 권한은 필요 없습니다.
ko.ClickNext=
ko.FinishedHeadingLabel=설치가 끝났습니다
ko.FinishedLabel=화면 맨 위 가운데에 마우스를 대면 다음 알람이 보입니다.%n%n설정과 종료는 작업 표시줄 오른쪽 「^」 안의 앱 아이콘에 있습니다.
ko.ClickFinish=
ja.WelcomeLabel1=[name]のインストール
ja.WelcomeLabel2=画面の上から、ねことなかまたちがアラームを知らせます。%n%nこのアカウントだけに入れるので、管理者の権限はいりません。
ja.ClickNext=
ja.FinishedHeadingLabel=インストールが終わりました
ja.FinishedLabel=画面のいちばん上の真ん中にマウスを合わせると、次のアラームが見えます。%n%n設定と終了は、タスクバー右側の「^」の中にあるアプリのアイコンから開けます。
ja.ClickFinish=
zh.WelcomeLabel1=安装 [name]
zh.WelcomeLabel2=猫咪和伙伴们会在屏幕顶部提醒你。%n%n只安装到当前登录的账户，不需要管理员权限。
zh.ClickNext=
zh.FinishedHeadingLabel=安装完成
zh.FinishedLabel=把鼠标移到屏幕顶部中间，就能看到下一个提醒。%n%n设置和退出都在任务栏右侧“^”中的应用图标里。
zh.ClickFinish=
hant.WelcomeLabel1=安裝 [name]
hant.WelcomeLabel2=貓咪和夥伴們會在螢幕上方提醒你。%n%n只安裝到目前登入的帳戶，不需要系統管理員權限。
hant.ClickNext=
hant.FinishedHeadingLabel=安裝完成
hant.FinishedLabel=把滑鼠移到螢幕上方中間，就能看到下一個提醒。%n%n設定和結束都在工作列右側「^」中的 App 圖示裡。
hant.ClickFinish=

[CustomMessages]
App=Dynyamic
ko.App={#Ko}
ja.App={#Ja}

[InstallDelete]
Type: filesandordirs; Name: {app}\resources
Type: files; Name: {app}\*.dll
Type: dirifempty; Name: {app}

[Files]
Source: ..\..\build\win-{#Arch}\Dynyamic\*; DestDir: {app}; Flags: recursesubdirs ignoreversion

[Icons]
Name: {userprograms}\{cm:App}; Filename: {app}\DynyamicApp.exe

[Run]
Filename: {app}\DynyamicApp.exe; Description: {cm:LaunchProgram,{cm:App}}; Flags: nowait postinstall skipifsilent

; 앱을 끄고, 앱이 밖에 만든 것(로그인할 때 켜기, AI 연결, 터미널 명령)을 거둔다. 알람과 설정은 남긴다
; 앱의 「지우기」는 파일을 먼저 휴지통에 보내고 이것을 부르므로 명령이 없을 수도 있다
[UninstallRun]
Filename: {app}\dynyamic.exe; Parameters: quit; Flags: runhidden skipifdoesntexist; RunOnceId: quit
Filename: {app}\dynyamic.exe; Parameters: login off; Flags: runhidden skipifdoesntexist; RunOnceId: login
Filename: {app}\dynyamic.exe; Parameters: ai rm claude; Flags: runhidden skipifdoesntexist; RunOnceId: claude
Filename: {app}\dynyamic.exe; Parameters: ai rm codex; Flags: runhidden skipifdoesntexist; RunOnceId: codex
Filename: {app}\dynyamic.exe; Parameters: ai rm command; Flags: runhidden skipifdoesntexist; RunOnceId: command

[UninstallDelete]
Type: filesandordirs; Name: {app}\resources
Type: files; Name: {app}\*.dll

[Code]
{ 첫 장에서 누르면 바로 깔린다 }
procedure CurPageChanged(CurPageID: Integer);
begin
  if CurPageID = wpWelcome then WizardForm.NextButton.Caption := SetupMessage(msgButtonInstall);
end;

{ 켜져 있는 앱의 파일은 바꿀 수 없다. 먼저 끈다 }
function PrepareToInstall(var NeedsRestart: Boolean): String;
var Code: Integer;
begin
  if FileExists(ExpandConstant('{app}\dynyamic.exe')) then
    Exec(ExpandConstant('{app}\dynyamic.exe'), 'quit', '', SW_HIDE, ewWaitUntilTerminated, Code);
  { 느린 컴퓨터에서는 지우기가 unins000.exe를 남긴다. 그대로 두면 이번 것이 unins001이 되어 앱의 「지우기」가 찾지 못한다 }
  if not FileExists(ExpandConstant('{app}\unins000.dat')) then DeleteFile(ExpandConstant('{app}\unins000.exe'));
end;
