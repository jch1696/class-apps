# 수업 앱 「자료 띄우기」 도우미
# 이 컴퓨터 안(127.0.0.1)에서만 듣는다. 받은 한글 파일을 이 컴퓨터의 한글 프로그램으로 PDF로 바꿔 돌려준다.
# 「문서 합치기」에서는 받은 한글 파일 여러 개를 차례대로 이어 붙여 한글(HWPX) 파일 하나로 돌려준다.
# 받은 파일과 만든 파일은 임시 폴더에 잠깐 두었다가 바로 지운다. 밖으로 보내는 것은 없다.
param([int]$Port = 17654)
$ErrorActionPreference = 'Stop'
$Allow = @('https://jch1696.github.io')
$MaxBytes = 80MB
$Dir = Split-Path -Parent $MyInvocation.MyCommand.Path
$LogFile = Join-Path $Dir 'helper.log'
function Log($t) { try { Add-Content -Path $LogFile -Value ((Get-Date -Format s) + ' ' + $t) -Encoding UTF8 } catch {} }

$script:hwp = $null; $script:proc = $null
function Find-HwpExe {
  try { $p = (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\Hwp.exe' -ErrorAction Stop).'(default)'; if ($p -and (Test-Path $p)) { return $p } } catch {}
  foreach ($root in @(${env:ProgramFiles(x86)}, $env:ProgramFiles)) {
    if (-not $root) { continue }
    $f = Get-ChildItem -Path (Join-Path $root 'Hnc'), (Join-Path $root 'HNC') -Filter 'Hwp.exe' -Recurse -ErrorAction SilentlyContinue | Sort-Object FullName -Descending | Select-Object -First 1
    if ($f) { return $f.FullName }
  }
  return $null
}
function Stop-Hwp {
  try { if ($script:hwp) { $script:hwp.Quit() } } catch {}
  try { if ($script:proc -and -not $script:proc.HasExited) { $script:proc.Kill() } } catch {}
  $script:hwp = $null; $script:proc = $null
}
function Start-Hwp {
  Stop-Hwp
  try { $script:hwp = New-Object -ComObject HWPFrame.HwpObject }
  catch {
    # 한글이 스스로 뜨지 않는 컴퓨터: 자동화용으로 먼저 띄운 뒤 다시 잇는다
    $exe = Find-HwpExe; if (-not $exe) { throw '한글 프로그램을 찾지 못했습니다.' }
    $script:proc = Start-Process -FilePath $exe -ArgumentList '-Automation' -PassThru
    Start-Sleep -Seconds 6
    try { $script:hwp = New-Object -ComObject HWPFrame.HwpObject } catch { throw '이 컴퓨터에 한글 자동화가 등록되어 있지 않습니다. 도우미를 새로 받아 install.cmd를 다시 실행하고, 허락 창에서 「예」를 눌러 주세요.' }
  }
  # 보안 모듈(한글 자동화용, 따로 깔아야 함)이 등록된 컴퓨터인지 본다
  $quiet = $false
  try { $quiet = [bool](Get-ItemProperty 'HKCU:\Software\HNC\HwpAutomation\Modules' -ErrorAction Stop).FilePathCheckerModule } catch {}
  if ($quiet) { try { [void]$script:hwp.RegisterModule('FilePathCheckDLL', 'FilePathCheckerModule') } catch { $quiet = $false } }
  # 보안 모듈이 있으면 창을 숨긴다. 없으면 한글이 「접근 허용」을 물어야 하므로 창을 보이게 둔다
  if ($quiet) { try { $script:hwp.XHwpWindows.Item(0).Visible = $false } catch {} }
  Log ("한글 연결됨 (조용히=" + $quiet + ")")
}
function Convert-Hwp([byte[]]$data, [string]$ext) {
  $tmp = Join-Path ([IO.Path]::GetTempPath()) ('hwp2pdf_' + [Guid]::NewGuid().ToString('N'))
  New-Item -ItemType Directory -Path $tmp | Out-Null
  try {
    $src = Join-Path $tmp ('in.' + $ext); $pdf = Join-Path $tmp 'out.pdf'
    [IO.File]::WriteAllBytes($src, $data)
    foreach ($try in 1, 2) {
      try {
        if (-not $script:hwp) { Start-Hwp }
        $fmt = 'HWP'; if ($ext -eq 'hwpx') { $fmt = 'HWPX' }
        [void]$script:hwp.Open($src, $fmt, 'forceopen:true')
        [void]$script:hwp.SaveAs($pdf, 'PDF', '')
        Start-Sleep -Milliseconds 400
        try { [void]$script:hwp.Clear(1) } catch {}
        if ((Test-Path $pdf) -and ((Get-Item $pdf).Length -gt 1000)) { return ,[IO.File]::ReadAllBytes($pdf) }
        throw 'PDF가 만들어지지 않았습니다.'
      } catch { Log ("변환 실패 " + $try + ": " + $_.Exception.Message); Stop-Hwp; if ($try -eq 2) { throw } }
    }
  } finally { Remove-Item -Path $tmp -Recurse -Force -ErrorAction SilentlyContinue }
}

# 문서 합치기: 첫 파일을 열고, 나머지를 문서 끝에 차례대로 끼워 넣는다(쪽 모양은 파일마다 그대로)
$script:mdir = $null; $script:mcount = 0; $script:mbytes = 0
function Merge-Reset {
  if ($script:mdir) { Remove-Item -Path $script:mdir -Recurse -Force -ErrorAction SilentlyContinue }
  $script:mdir = $null; $script:mcount = 0; $script:mbytes = 0
}
function Merge-Add([byte[]]$data, [string]$ext) {
  if (-not $script:mdir) { $script:mdir = Join-Path ([IO.Path]::GetTempPath()) ('hwpmerge_' + [Guid]::NewGuid().ToString('N')); New-Item -ItemType Directory -Path $script:mdir | Out-Null }
  $script:mcount++; $script:mbytes += $data.Length
  [IO.File]::WriteAllBytes((Join-Path $script:mdir (('{0:d3}' -f $script:mcount) + '.' + $ext)), $data)
}
function Merge-Insert([string]$file, [int]$keep) {
  [void]$script:hwp.HAction.Run('MoveDocEnd')
  $ps = $script:hwp.HParameterSet.HInsertFile
  [void]$script:hwp.HAction.GetDefault('InsertFile', $ps.HSet)
  $ps.filename = $file
  $ps.KeepSection = $keep; $ps.KeepCharshape = $keep; $ps.KeepParashape = $keep; $ps.KeepStyle = $keep
  return [bool]$script:hwp.HAction.Execute('InsertFile', $ps.HSet)
}
function Merge-Hwp {
  $files = @(Get-ChildItem -Path $script:mdir -File | Where-Object { $_.Name -match '^\d{3}\.hwpx?$' } | Sort-Object Name)
  if ($files.Count -lt 1) { throw '합칠 파일이 없습니다.' }
  foreach ($try in 1, 2) {
    $step = '한글 프로그램을 여는 중'
    try {
      if (-not $script:hwp) { Start-Hwp }
      $step = '1번째 파일을 여는 중'
      $fmt = 'HWP'; if ($files[0].Extension -eq '.hwpx') { $fmt = 'HWPX' }
      if (-not $script:hwp.Open($files[0].FullName, $fmt, 'forceopen:true')) { throw '열리지 않았습니다(암호나 배포용 문서인지 확인).' }
      for ($i = 1; $i -lt $files.Count; $i++) {
        $step = ('' + ($i + 1) + '번째 파일을 끼워 넣는 중')
        # 쪽 모양을 지키며 넣기가 안 되면, 지키지 않고 한 번 더 넣어 본다
        if (-not (Merge-Insert $files[$i].FullName 1)) {
          Log ("끼워 넣기 다시(모양 안 지킴): " + ($i + 1) + "번째")
          if (-not (Merge-Insert $files[$i].FullName 0)) { throw '한글이 끼워 넣기를 거절했습니다(암호나 배포용 문서인지 확인).' }
        }
      }
      # HWPX로 저장이 안 되면 HWP로 저장한다
      foreach ($f in 'HWPX', 'HWP') {
        $step = ($f + '로 저장하는 중')
        $out = Join-Path $script:mdir ('merged.' + $f.ToLower())
        if (Test-Path $out) { Remove-Item $out -Force }
        $okSave = $false; try { $okSave = [bool]$script:hwp.SaveAs($out, $f, '') } catch { Log ("저장 실패 " + $f + ": " + $_.Exception.Message) }
        Start-Sleep -Milliseconds 400
        if ((Test-Path $out) -and ((Get-Item $out).Length -gt 500)) { try { [void]$script:hwp.Clear(1) } catch {}; return ,[IO.File]::ReadAllBytes($out) }
        Log ("저장 안 됨 " + $f + " (돌려준 값=" + $okSave + ")")
      }
      throw '합친 파일이 만들어지지 않았습니다.'
    } catch { $m = $step + ': ' + $_.Exception.Message; Log ("합치기 실패 " + $try + ": " + $m); Stop-Hwp; if ($try -eq 2) { throw $m } }
  }
}
function Err-Json([string]$m) {
  $m = ($m -replace '[\\"]', ' ' -replace '[\r\n\t]+', ' ')
  if ($m.Length -gt 300) { $m = $m.Substring(0, 300) }
  return (Json ('{"ok":false,"msg":"' + $m + '"}'))
}

function Send-Reply($stream, [int]$code, [string]$ctype, [byte[]]$body, [string]$origin) {
  $text = @{200='OK';204='No Content';400='Bad Request';403='Forbidden';404='Not Found';413='Payload Too Large';500='Internal Server Error'}[$code]
  $h = "HTTP/1.1 $code $text`r`n"
  if ($origin) { $h += "Access-Control-Allow-Origin: $origin`r`nVary: Origin`r`nAccess-Control-Allow-Methods: GET, POST, OPTIONS`r`nAccess-Control-Allow-Headers: Content-Type`r`nAccess-Control-Allow-Private-Network: true`r`n" }
  $h += "Content-Type: $ctype`r`nContent-Length: $($body.Length)`r`nCache-Control: no-store`r`nConnection: close`r`n`r`n"
  $hb = [Text.Encoding]::ASCII.GetBytes($h); $stream.Write($hb, 0, $hb.Length)
  if ($body.Length) { $stream.Write($body, 0, $body.Length) }
  $stream.Flush()
}
function Json([string]$s) { return ,[Text.Encoding]::UTF8.GetBytes($s) }
function Handle($client) {
  $s = $client.GetStream(); $s.ReadTimeout = 20000; $s.WriteTimeout = 20000
  $ms = New-Object IO.MemoryStream; $buf = New-Object byte[] 65536; $hEnd = -1
  while ($hEnd -lt 0) {
    $n = $s.Read($buf, 0, $buf.Length); if ($n -le 0) { return }
    $ms.Write($buf, 0, $n); if ($ms.Length -gt 32768 -and $hEnd -lt 0) { $a = $ms.ToArray() } else { $a = $ms.ToArray() }
    for ($i = 0; $i -le $a.Length - 4; $i++) { if ($a[$i] -eq 13 -and $a[$i+1] -eq 10 -and $a[$i+2] -eq 13 -and $a[$i+3] -eq 10) { $hEnd = $i; break } }
    if ($hEnd -lt 0 -and $ms.Length -gt 32768) { return }
  }
  $all = $ms.ToArray(); $lines = [Text.Encoding]::ASCII.GetString($all, 0, $hEnd) -split "`r`n"
  $req = $lines[0] -split ' '; $method = $req[0]; $path = ($req[1] -split '\?')[0]
  $hd = @{}; foreach ($ln in $lines[1..($lines.Length - 1)]) { $k = $ln.IndexOf(':'); if ($k -gt 0) { $hd[$ln.Substring(0, $k).Trim().ToLower()] = $ln.Substring($k + 1).Trim() } }
  $origin = $null; if ($Allow -contains $hd['origin']) { $origin = $hd['origin'] }
  if (-not $origin) { Send-Reply $s 403 'application/json' (Json '{"ok":false}') $null; return }
  if ($method -eq 'OPTIONS') { Send-Reply $s 204 'text/plain' (New-Object byte[] 0) $origin; return }
  if ($method -eq 'GET' -and $path -eq '/ping') { Send-Reply $s 200 'application/json' (Json '{"ok":true,"app":"hwp2pdf","v":4,"merge":true}') $origin; return }
  if ($method -eq 'POST' -and ($path -eq '/convert/hwp' -or $path -eq '/convert/hwpx')) {
    $len = 0; [void][int]::TryParse($hd['content-length'], [ref]$len)
    if ($len -le 0 -or $len -gt $MaxBytes) { Send-Reply $s 413 'application/json' (Json '{"ok":false}') $origin; return }
    $body = New-Object byte[] $len; $have = $all.Length - ($hEnd + 4); if ($have -gt $len) { $have = $len }
    if ($have -gt 0) { [Array]::Copy($all, $hEnd + 4, $body, 0, $have) }
    while ($have -lt $len) { $n = $s.Read($body, $have, $len - $have); if ($n -le 0) { return }; $have += $n }
    try {
      $t = Get-Date; $pdf = Convert-Hwp $body ($path -split '/')[-1]
      Log ("변환 " + $len + " → " + $pdf.Length + " 바이트, " + [math]::Round(((Get-Date) - $t).TotalSeconds, 1) + "초")
      Send-Reply $s 200 'application/pdf' $pdf $origin
    } catch { Log ("오류: " + $_.Exception.Message); Send-Reply $s 500 'application/json' (Json '{"ok":false}') $origin }
    return
  }
  if ($method -eq 'POST' -and $path -eq '/merge/start') { Merge-Reset; Send-Reply $s 200 'application/json' (Json '{"ok":true}') $origin; return }
  if ($method -eq 'POST' -and ($path -eq '/merge/add/hwp' -or $path -eq '/merge/add/hwpx')) {
    $len = 0; [void][int]::TryParse($hd['content-length'], [ref]$len)
    if ($len -le 0 -or $len -gt $MaxBytes -or $script:mcount -ge 60 -or ($script:mbytes + $len) -gt 300MB) { Send-Reply $s 413 'application/json' (Json '{"ok":false}') $origin; return }
    $body = New-Object byte[] $len; $have = $all.Length - ($hEnd + 4); if ($have -gt $len) { $have = $len }
    if ($have -gt 0) { [Array]::Copy($all, $hEnd + 4, $body, 0, $have) }
    while ($have -lt $len) { $n = $s.Read($body, $have, $len - $have); if ($n -le 0) { return }; $have += $n }
    try { Merge-Add $body ($path -split '/')[-1]; Send-Reply $s 200 'application/json' (Json ('{"ok":true,"n":' + $script:mcount + '}')) $origin }
    catch { Log ("오류: " + $_.Exception.Message); Send-Reply $s 500 'application/json' (Json '{"ok":false}') $origin }
    return
  }
  if ($method -eq 'POST' -and $path -eq '/merge/done') {
    try {
      $t = Get-Date; $n = $script:mcount; $r = Merge-Hwp
      Log ("합치기 " + $n + "개 → " + $r.Length + " 바이트, " + [math]::Round(((Get-Date) - $t).TotalSeconds, 1) + "초")
      Send-Reply $s 200 'application/octet-stream' $r $origin
    } catch { Log ("오류: " + $_.Exception.Message); Send-Reply $s 500 'application/json' (Err-Json ([string]$_.Exception.Message)) $origin }
    finally { Merge-Reset }
    return
  }
  Send-Reply $s 404 'application/json' (Json '{"ok":false}') $origin
}

$listener = New-Object Net.Sockets.TcpListener ([Net.IPAddress]::Loopback), $Port
try { $listener.Start() } catch { exit 0 }   # 이미 떠 있음
Log "시작 $Port"
try {
  while ($true) {
    $c = $listener.AcceptTcpClient()
    try { Handle $c } catch { Log ("처리 오류: " + $_.Exception.Message) } finally { $c.Close() }
  }
} finally { Merge-Reset; Stop-Hwp; $listener.Stop() }
