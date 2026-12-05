# AI-HUB lecture review helper (read-mostly). Windows PowerShell 5.1.
# List:  .\scripts\lecture-review.ps1
# Mark reviewed:  .\scripts\lecture-review.ps1 -Mark L12,L13
# Flag as needing update:  .\scripts\lecture-review.ps1 -Flag L45 -Note "product renamed"
[CmdletBinding()]
param(
  [string[]]$Mark = @(),
  [string[]]$Flag = @(),
  [string]$Note = ""
)
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$path = Join-Path $root 'knowledge-packs\lecture-lifecycle.json'
$utf8 = New-Object Text.UTF8Encoding($false)
$lc = [IO.File]::ReadAllText($path, $utf8) | ConvertFrom-Json
$packPath = Join-Path $root 'knowledge-packs\audio-lectures-ja.json'
$pack = [IO.File]::ReadAllText($packPath, $utf8) | ConvertFrom-Json
$titles = @{}
foreach ($l in $pack.lessons) { $titles[$l.id] = $l.title }
$today = (Get-Date).ToString('yyyy-MM-dd')
$changed = $false
foreach ($id in $Mark) {
  $e = $lc.lectures.$id
  if (-not $e) { Write-Host ('unknown id: ' + $id); continue }
  $e.reviewedAt = $today; $e.status = 'current'; $e.note = ''
  $changed = $true; Write-Host ('marked reviewed: ' + $id)
}
foreach ($id in $Flag) {
  $e = $lc.lectures.$id
  if (-not $e) { Write-Host ('unknown id: ' + $id); continue }
  $e.status = 'needs-update'; $e.note = $Note
  $changed = $true; Write-Host ('flagged: ' + $id)
}
if ($changed) { [IO.File]::WriteAllText($path, ($lc | ConvertTo-Json -Depth 6), $utf8) }
$rows = @()
foreach ($p in $lc.lectures.PSObject.Properties) {
  $id = $p.Name; $e = $p.Value
  $days = [int]((Get-Date) - [datetime]::ParseExact($e.reviewedAt, 'yyyy-MM-dd', $null)).TotalDays
  $limit = [int]$e.reviewEveryDays
  $due = ($days -ge $limit) -or ($e.status -ne 'current')
  if ($due) {
    $rows += [pscustomobject]@{ Id = $id; Status = $e.status; DaysSince = $days; Every = $limit; Title = $titles[$id]; Note = $e.note }
  }
}
if ($rows.Count -eq 0) { Write-Host 'No lectures are due for review.' }
else { $rows | Sort-Object Id | Format-Table -AutoSize | Out-String -Width 200 | Write-Host }
Write-Host 'After editing lecture text, mark it reviewed with -Mark. To retire one, use lecture-retire.ps1.'
