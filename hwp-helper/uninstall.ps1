# 「자료 띄우기」 도우미 지우기
$dst = Join-Path $env:LOCALAPPDATA 'ClassAppsHwpHelper'
Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.CommandLine -like '*ClassAppsHwpHelper*helper.ps1*' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
Remove-Item (Join-Path ([Environment]::GetFolderPath('Startup')) 'ClassAppsHwpHelper.cmd') -Force -ErrorAction SilentlyContinue
Remove-Item $dst -Recurse -Force -ErrorAction SilentlyContinue
Write-Host ''
Write-Host '  도우미를 지웠습니다.' -ForegroundColor Green
Write-Host ''
