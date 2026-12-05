# AI-HUB lecture retirement. Windows PowerShell 5.1.
# Dry run (default):  .\scripts\lecture-retire.ps1 -Id L12 -ReplacedBy L73 -Reason "tool is obsolete"
# Do it:              add -Apply
# Moves the lesson to knowledge-packs\archive\retired-lectures.json (restorable), deletes its MP3 files,
# bumps the service worker cache, and stages the changes. It does NOT commit or push.
[CmdletBinding()]
param(
  [Parameter(Mandatory = $true)][ValidatePattern('^L[0-9]{2,3}$')][string]$Id,
  [string]$ReplacedBy = "",
  [string]$Reason = "",
  [switch]$Apply
)
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$utf8 = New-Object Text.UTF8Encoding($false)
$packPath = Join-Path $root 'knowledge-packs\audio-lectures-ja.json'
$text = [IO.File]::ReadAllText($packPath, $utf8)
$nl = if ($text.Contains("`r`n")) { "`r`n" } else { "`n" }
$startMark = '    {' + $nl + '      "id": "' + $Id + '"'
$start = $text.IndexOf($startMark)
if ($start -lt 0) { throw ('lecture not found in JSON: ' + $Id) }
$endMark = $nl + '    }'
$endIdx = $text.IndexOf($endMark, $start)
if ($endIdx -lt 0) { throw 'block end not found' }
$blockEnd = $endIdx + $endMark.Length
$block = $text.Substring($start, $blockEnd - $start)
if ($ReplacedBy) {
  if ($text.IndexOf('"id": "' + $ReplacedBy + '"') -lt 0) { Write-Host ('warning: ReplacedBy lecture not in JSON yet: ' + $ReplacedBy) }
}
Write-Host ('target: ' + $Id)
Write-Host ('files to delete: audio\lectures\voicevox\' + $Id + '.mp3, audio\lectures\en\' + $Id + '.mp3 (if present)')
if (-not $Apply) { Write-Host 'DRY RUN. Nothing changed. Add -Apply to execute.'; return }
$status = (& git -C $root status --porcelain)
if ($status) { throw 'uncommitted changes exist. Commit or stash them first.' }
if ($text.Length -gt ($blockEnd) -and $text[$blockEnd] -eq ',') {
  $cut = $blockEnd + 1
  if ($text.Substring($cut, $nl.Length) -eq $nl) { $cut += $nl.Length }
  $newText = $text.Remove($start, $cut - $start)
} else {
  $prev = $text.LastIndexOf(',', $start)
  $newText = $text.Remove($prev, $blockEnd - $prev)
}
$null = $newText | ConvertFrom-Json
$lesson = $block.TrimEnd().TrimEnd(',') | ConvertFrom-Json
$archDir = Join-Path $root 'knowledge-packs\archive'
New-Item -ItemType Directory -Force -Path $archDir | Out-Null
$archPath = Join-Path $archDir 'retired-lectures.json'
$list = @()
if (Test-Path $archPath) { $list = @(([IO.File]::ReadAllText($archPath, $utf8) | ConvertFrom-Json).retired) }
$lesson | Add-Member -NotePropertyName retiredAt -NotePropertyValue (Get-Date).ToString('yyyy-MM-dd') -Force
$lesson | Add-Member -NotePropertyName replacedBy -NotePropertyValue $ReplacedBy -Force
$lesson | Add-Member -NotePropertyName reason -NotePropertyValue $Reason -Force
$list += $lesson
[IO.File]::WriteAllText($archPath, (([pscustomobject]@{ retired = $list }) | ConvertTo-Json -Depth 8), $utf8)
[IO.File]::WriteAllText($packPath, $newText, $utf8)
$lcPath = Join-Path $root 'knowledge-packs\lecture-lifecycle.json'
if (Test-Path $lcPath) {
  $lc = [IO.File]::ReadAllText($lcPath, $utf8) | ConvertFrom-Json
  if ($lc.lectures.$Id) { $lc.lectures.PSObject.Properties.Remove($Id) }
  [IO.File]::WriteAllText($lcPath, ($lc | ConvertTo-Json -Depth 6), $utf8)
}
foreach ($rel in @(('audio\lectures\voicevox\' + $Id + '.mp3'), ('audio\lectures\en\' + $Id + '.mp3'))) {
  $f = Join-Path $root $rel
  if (Test-Path $f) { & git -C $root rm -q -f -- ($rel -replace '\\', '/') 2>&1 | Out-Null }
}
$swPath = Join-Path $root 'sw.js'
$sw = [IO.File]::ReadAllText($swPath, $utf8)
$m = [regex]::Match($sw, "ai-hub-offline-v(\d+)")
if ($m.Success) {
  $nv = [int]$m.Groups[1].Value + 1
  $sw = $sw.Replace($m.Value, 'ai-hub-offline-v' + $nv)
  [IO.File]::WriteAllText($swPath, $sw, $utf8)
  Write-Host ('cache bumped to v' + $nv)
}
& git -C $root add -A 2>&1 | Out-Null
Write-Host ('[OK] retired ' + $Id + ' (staged, not committed).')
Write-Host ('Next: git commit -m "retire lecture ' + $Id + '" ; git push origin HEAD')
Write-Host 'On iPhone: open the app twice, then press the offline save button again.'
