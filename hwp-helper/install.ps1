# 「자료 띄우기」 도우미 설치: 내 계정 폴더에 복사하고, 로그인할 때 켜지게 한 뒤 바로 켠다. 관리자 권한은 쓰지 않는다.
$ErrorActionPreference = 'Stop'
$src = Split-Path -Parent $MyInvocation.MyCommand.Path
$dst = Join-Path $env:LOCALAPPDATA 'ClassAppsHwpHelper'
Write-Host ''
Write-Host '  자료 띄우기 도우미를 설치합니다.' -ForegroundColor Cyan
Write-Host ''
# 1) 한글 프로그램이 있는지
$hasHwp = $false
try { $null = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\Hwp.exe' -ErrorAction Stop; $hasHwp = $true } catch {}
if (-not $hasHwp) { foreach ($r in @(${env:ProgramFiles(x86)}, $env:ProgramFiles)) { if ($r -and ((Test-Path (Join-Path $r 'Hnc')) -or (Test-Path (Join-Path $r 'HNC')))) { $hasHwp = $true } } }
if (-not $hasHwp) { Write-Host '  이 컴퓨터에서 한글 프로그램을 찾지 못했습니다. 설치하지 않고 끝냅니다.' -ForegroundColor Yellow; return }
# 한글 자동화(HWPFrame.HwpObject)가 윈도우에 등록되어 있지 않으면 등록한다. 관리자 허락 창이 한 번 뜬다
$reg = $false; try { $reg = [bool][type]::GetTypeFromProgID('HWPFrame.HwpObject') } catch {}
if (-not $reg) {
  $exe = $null
  try { $exe = (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\Hwp.exe' -ErrorAction Stop).'(default)' } catch {}
  if (-not $exe -or -not (Test-Path $exe)) { foreach ($r in @(${env:ProgramFiles(x86)}, $env:ProgramFiles)) { if ($r -and -not $exe) { $f = Get-ChildItem -Path (Join-Path $r 'Hnc') -Filter 'Hwp.exe' -Recurse -ErrorAction SilentlyContinue | Sort-Object FullName -Descending | Select-Object -First 1; if ($f) { $exe = $f.FullName } } } }
  if ($exe) {
    Write-Host '  한글 자동화가 등록되어 있지 않아 등록합니다. 허락을 묻는 창이 뜨면 「예」를 눌러 주세요.' -ForegroundColor Yellow
    try { Start-Process -FilePath $exe -ArgumentList '-regserver' -Verb RunAs -Wait } catch { Write-Host '  등록하지 못했습니다(허락하지 않음).' -ForegroundColor Yellow }
    Start-Sleep -Seconds 2
  }
}
# 전에 켜 둔 도우미가 있으면 끈다(끄지 않으면 옛 도우미가 계속 돈다)
Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.CommandLine -like '*ClassAppsHwpHelper*helper.ps1*' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
Start-Sleep -Milliseconds 500
# 2) 복사
New-Item -ItemType Directory -Force -Path $dst | Out-Null
Copy-Item (Join-Path $src 'helper.ps1') (Join-Path $dst 'helper.ps1') -Force
Unblock-File (Join-Path $dst 'helper.ps1') -ErrorAction SilentlyContinue
# 3) 로그인할 때 켜지게
$startup = [Environment]::GetFolderPath('Startup')
$line = '@start "" /min powershell -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File "' + (Join-Path $dst 'helper.ps1') + '"'
Set-Content -Path (Join-Path $startup 'ClassAppsHwpHelper.cmd') -Value $line -Encoding Default
# 4) 바로 켜기
Start-Process powershell -ArgumentList '-NoProfile','-WindowStyle','Hidden','-ExecutionPolicy','Bypass','-File',('"' + (Join-Path $dst 'helper.ps1') + '"') -WindowStyle Hidden
Start-Sleep -Seconds 2
$ok = $false
try { $c = New-Object Net.Sockets.TcpClient; $c.Connect('127.0.0.1', 17654); $ok = $c.Connected; $c.Close() } catch {}
if ($ok) {
  Write-Host '  설치했습니다.' -ForegroundColor Green
  Write-Host '  자료 띄우기를 새로고침한 뒤 한글 파일을 넣어 보세요.'
  Write-Host '  브라우저가 물으면 「허용」을 누르세요.'
  Write-Host '  한글이 「접근 허용」을 물으면 「모두 허용」을 누르세요.'
} else {
  Write-Host '  도우미가 켜지지 않았습니다. 학교 보안 프로그램이 막았을 수 있습니다.' -ForegroundColor Yellow
}
Write-Host ''
