# 윈도우 앱을 만든다: powershell -File win\build.ps1 [-Arch arm64|x64] [-Resources 폴더] [-WebView2 폴더] [-Release] [-Store]
# 필요한 것: Visual Studio 2022(C++), Swift 6.4, Python 3(Resources를 주면 없어도 된다), -Release는 Inno Setup 6
# 나오는 것: build\win-<arch>\Dynyamic\ (DynyamicApp.exe = 앱, dynyamic.exe = 명령, 같은 코드)
param([string]$Arch = $(if ($env:PROCESSOR_ARCHITECTURE -eq 'ARM64') { 'arm64' } else { 'x64' }), [string]$Resources, [string]$Fonts, [string]$WebView2, [switch]$Release, [switch]$Store)
$ErrorActionPreference = 'Stop'
Set-Location (Split-Path $PSScriptRoot)
function Run($exe) { & $exe @args; if ($LASTEXITCODE) { throw "$exe -> $LASTEXITCODE" } }
$version = [regex]::Match((Get-Content build.sh -Raw), '(?m)^version=(\S+)').Groups[1].Value   # 버전은 맥과 한 곳에서 정한다
$work = "build\win-$Arch"; $app = "$work\Dynyamic"
Remove-Item $app -Recurse -Force -ErrorAction Ignore
New-Item -ItemType Directory $app, "$work\obj" -Force | Out-Null

# 남의 파일은 정해 둔 판만 받고, 받은 것이 그것인지 본다. 폴더를 주면 그것을 쓴다
function Get-Part($url, $file, $sha) {
    if ((Test-Path $file) -and (Get-FileHash $file).Hash -eq $sha) { return }
    curl.exe -sSfL -o $file $url; if ($LASTEXITCODE -or (Get-FileHash $file).Hash -ne $sha) { throw "받은 파일이 다르다: $url" }
}
New-Item -ItemType Directory build\parts\webview2, build\parts\fonts -Force | Out-Null
if (!$WebView2) {
    $WebView2 = 'build\parts\webview2'
    Get-Part 'https://www.nuget.org/api/v2/package/Microsoft.Web.WebView2/1.0.4443.33' build\parts\webview2.zip a570cb0767db31c525040c4f889aa32cedbd71ff92d5fc2e0e98b85f9530d44b
    Run "$env:SystemRoot\System32\tar.exe" -xf build\parts\webview2.zip -C $WebView2
}
if (!$Fonts -and !$Resources) {
    $Fonts = 'build\parts\fonts'; $from = 'https://raw.githubusercontent.com/google/fonts/d50d12f162efc7bde4ce60f64b03949c56c9f317/ofl/notosans'
    Get-Part "${from}kr/OFL.txt" "$Fonts\OFL.txt" 1c05c68c34f9708415aada51f17e1b0092d2cea709bf4a94cd38114f9e73d7d9
    foreach ($f in @{ KR = '194018e6b2b293a7964f037b25c0249ce1418bc9ab3c971060a03aa57861e252'; JP = 'c2f3b4d463500a2ddcd3849cded1fceeb9fd6d1c32e6cbecd568453ba50fc68f'; SC = 'a3041811a78c361b1de50f953c805e0244951c21c5bd412f7232ef0d899af0da'; TC = '864727d210d54f2537bbe23b3a839436c3992af72de9322af5270897246bd44f' }.GetEnumerator()) {
        Get-Part "$from$($f.Key.ToLower())/NotoSans$($f.Key)%5Bwght%5D.ttf" "$Fonts\NotoSans$($f.Key).ttf" $f.Value
    }
}

# Visual Studio의 도구
$vs = & "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe" -latest -products * -property installationPath
$here = if ($env:PROCESSOR_ARCHITECTURE -eq 'ARM64') { 'arm64' } else { 'x64' }
$kit = if ($here -eq $Arch) { $Arch } else { "${here}_$Arch" }
cmd /c "`"$vs\VC\Auxiliary\Build\vcvarsall.bat`" $kit >nul && set" | ForEach-Object { if ($_ -match '^([^=]+)=(.*)$') { Set-Item "env:$($Matches[1])" $Matches[2] } }
if (!$env:VCToolsInstallDir) { throw 'Visual Studio의 C++ 도구가 없다' }

# 창과 트레이, 소리 (C++), 아이콘과 버전
Run cl /nologo /c /std:c++17 /EHsc /O2 /MD /utf-8 /DUNICODE /D_UNICODE /I "$WebView2\build\native\include" /I win win\host.cpp "/Fo$work\obj\host.obj"
Run rc /nologo "/dVER=$($version -replace '\.', ','),0" "/dVERS=\`"$version\`"" /i win /fo "$work\obj\app.res" win\app.rc

# 앱 (Swift). -O는 쓰지 않는다: 까닭은 build.sh
$triple = @{ arm64 = 'aarch64'; x64 = 'x86_64' }[$Arch] + '-unknown-windows-msvc'
$test = Start-Process swiftc "-swift-version 5 -target $triple Sources\Core.swift Tests\main.swift -module-name coretests -o $work\core-tests.exe" -NoNewWindow -PassThru; $null = $test.Handle
$src = 'Core', 'Env', 'Update', 'SettingsView', 'main' | ForEach-Object { "Sources\$_.swift" }
Run swiftc -swift-version 5 -target $triple -D WINUI -I win\host @src win\Win.swift win\WinApp.swift "$work\obj\host.obj" "$work\obj\app.res" -Xlinker /MANIFEST:NO -module-name dynyamic -o "$app\dynyamic.exe"
Copy-Item "$app\dynyamic.exe" "$app\DynyamicApp.exe"
Run editbin /nologo /SUBSYSTEM:WINDOWS "$app\DynyamicApp.exe"
Remove-Item "$app\*" -Include *.lib, *.exp, *.pdb

# 함께 들어갈 DLL: 실행 파일이 부르는 것을 끝까지 따라간다
Copy-Item "$WebView2\build\native\$Arch\WebView2Loader.dll" $app
$swift = @($env:Path -split ';' | Where-Object { $_ -like '*\Swift\Runtimes\*' })
if ($here -ne $Arch) {      # 다른 종류의 것은 Swift가 병합 모듈(.msm)로만 준다. 거기서 꺼낸다
    $swift = "$((Get-Location).Path)\build\swift-$Arch"
    if (!(Test-Path "$swift\swiftCore.dll")) {
        Remove-Item $swift -Recurse -Force -ErrorAction Ignore; New-Item -ItemType Directory $swift | Out-Null      # 남은 파일이 있으면 MsiDb가 창을 띄우고 기다린다
        $msm = (Get-ChildItem "$env:LOCALAPPDATA\Programs\Swift\Redistributables\*\rtl.shared.$(@{ arm64 = 'arm64'; x64 = 'amd64' }[$Arch]).msm" | Select-Object -Last 1).FullName
        Start-Process "$env:WindowsSdkVerBinPath\x86\MsiDb.exe" "-d `"$msm`" -x MergeModule.CABinet" -WorkingDirectory $swift -Wait
        Run expand.exe "$swift\MergeModule.CABinet" '-F:*' $swift | Out-Null
        $rows = (New-Object -ComObject WindowsInstaller.Installer).OpenDatabase($msm, 0).OpenView('SELECT `File`, `FileName` FROM `File`'); $rows.Execute()
        while ($r = $rows.Fetch()) { Move-Item "$swift\$($r.StringData(1))" "$swift\$($r.StringData(2).Split('|')[-1])" -Force }
        Remove-Item "$swift\MergeModule.CABinet"
    }
    $env:Path = "$swift;$env:Path"      # 아래의 규칙 시험도 이것을 쓴다
}
$from = @($swift) + (Get-ChildItem "$env:VCToolsRedistDir$Arch\*.CRT").FullName
$todo = [Collections.Queue]@("$app\dynyamic.exe", "$app\WebView2Loader.dll"); $seen = @{}
while ($todo.Count) {
    foreach ($m in (dumpbin /nologo /dependents $todo.Dequeue() | Select-String '^\s+(\S+\.dll)\s*$')) {
        $dll = $m.Matches[0].Groups[1].Value
        if ($seen[$dll]) { continue }
        $seen[$dll] = 1
        $p = $from | ForEach-Object { Join-Path $_ $dll } | Where-Object { Test-Path $_ } | Select-Object -First 1
        if ($p) { Copy-Item $p $app; $todo.Enqueue("$app\$dll") }
        elseif (!(Test-Path "$env:SystemRoot\System32\$dll") -and $dll -notlike 'api-ms-*') { throw "$dll 을 찾지 못했다" }
    }
}

# 화면과 문구
if (!$Resources) { $Resources = "$work\resources"; Run python win\words.py $Resources $Fonts }
Copy-Item $Resources "$app\resources" -Recurse
$root = (Resolve-Path $app).Path
# 옛 버전이 새 버전의 이 파일을 읽는다. 열쇠의 이름과 뜻을 바꾸지 않는다
$files = @(Get-ChildItem $app -Recurse -File | ForEach-Object { $_.FullName.Substring($root.Length + 1) -replace '\\', '/' }) + 'resources/app.json' | Sort-Object -Unique
$json = [ordered]@{ id = 'studio.highsoul.dynyamic'; version = $version; os = '10.0.19041'; arch = $Arch; files = $files } | ConvertTo-Json
[IO.File]::WriteAllText("$root\resources\app.json", $json)
$test.WaitForExit(); if ($test.ExitCode) { throw '규칙 시험이 빌드되지 않는다' }
if ($here -eq $Arch -or $here -eq 'arm64') { Run "$work\core-tests.exe" "$app\resources\web" }
if ($Release) {
    $name = "Dynyamic-$version-windows-$Arch"; Remove-Item "build\$name.zip", "build\$name-setup.exe" -ErrorAction Ignore
    Run tar -a -cf "build\$name.zip" -C $work Dynyamic      # 앱이 스스로 업데이트할 때 받는 것
    # 설치 파일. 앱 이름은 strings.json의 것을 쓴다
    $iscc = "$env:LOCALAPPDATA\Programs\Inno Setup 6\ISCC.exe", "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe" | Where-Object { Test-Path $_ } | Select-Object -First 1
    if (!$iscc) { throw 'Inno Setup 6이 없다: winget install JRSoftware.InnoSetup' }
    $words = Get-Content "$app\resources\web\strings.json" -Raw -Encoding UTF8 | ConvertFrom-Json
    Run $iscc /Qp "/DVersion=$version" "/DArch=$Arch" "/DKo=$($words.ko.app)" "/DJa=$($words.ja.app)" win\setup\setup.iss
}
if ($Store) {
    # Store에 내는 묶음. Store가 서명하므로 여기서는 서명하지 않는다. 이름과 만든 곳은 Partner Center가 정해 준 값을 DYNYAMIC_STORE_NAME·DYNYAMIC_STORE_PUBLISHER로 넣는다
    $box = "$work\store"; $msix = "build\Dynyamic-$version-windows-$Arch.msix"; Remove-Item $box, $msix -Recurse -Force -ErrorAction Ignore
    New-Item -ItemType Directory "$box\store", "$work\pri" -Force | Out-Null; Copy-Item win\store\*.png "$box\store"
    $words = Get-Content "$app\resources\web\strings.json" -Raw -Encoding UTF8 | ConvertFrom-Json
    foreach ($l in @{ en = 'en'; ko = 'ko'; ja = 'ja'; 'zh-Hans' = 'zh'; 'zh-Hant' = 'zh-Hant' }.GetEnumerator()) {
        New-Item -ItemType Directory "$box\Strings\$($l.Key)" -Force | Out-Null
        [IO.File]::WriteAllText("$((Resolve-Path $box).Path)\Strings\$($l.Key)\Resources.resw", "<root><resheader name=`"resmimetype`"><value>text/microsoft-resx</value></resheader><resheader name=`"version`"><value>2.0</value></resheader><data name=`"app`" xml:space=`"preserve`"><value>$($words.($l.Value).app)</value></data></root>")
    }
    $x = Get-Content win\store\AppxManifest.xml -Raw -Encoding UTF8
    $who = @{ name = $env:DYNYAMIC_STORE_NAME; publisher = $env:DYNYAMIC_STORE_PUBLISHER; version = $version; arch = $Arch }
    if (!$who.name) { $who.name = 'HIGHSOULSTUDIO.Dynyamic'; $who.publisher = 'CN=HIGHSOUL STUDIO' }     # 시험용
    foreach ($k in $who.Keys) { $x = $x.Replace("{$k}", $who[$k]) }
    [IO.File]::WriteAllText("$((Resolve-Path $box).Path)\AppxManifest.xml", $x)
    Run makepri createconfig /cf "$work\pri\config.xml" /dq en /pv 10.0.0 /o | Out-Null
    $c = "$((Resolve-Path "$work\pri").Path)\config.xml"; [IO.File]::WriteAllText($c, ([IO.File]::ReadAllText($c) -replace '(?s)<packaging>.*?</packaging>', ''))     # 언어마다 다른 묶음으로 쪼개지 않는다
    Run makepri new /pr $box /cf "$work\pri\config.xml" /mn "$box\AppxManifest.xml" /of "$box\resources.pri" /o | Out-Null
    Remove-Item "$box\Strings" -Recurse; Copy-Item "$app\*" $box -Recurse
    Run makeappx pack /d $box /p $msix /o | Out-Null
}
