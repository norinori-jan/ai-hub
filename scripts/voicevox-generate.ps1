# AI-HUB VOICEVOX MP3 lecture audio generator
# Requires: Windows PowerShell 5.1+, VOICEVOX app/engine, and ffmpeg on PATH.
# Only MP3 files are kept in the output directory. WAV is temporary.
[CmdletBinding()]
param(
  [string]$LessonsJson = (Join-Path $PSScriptRoot "..\knowledge-packs\audio-lectures-ja.json"),
  [string]$OutputDirectory = (Join-Path $PSScriptRoot "..\audio\lectures\voicevox"),
  [string]$ApiBase = "http://127.0.0.1:50021",
  [string]$LessonId = "",
  [int]$SpeakerId = -1,
  [int]$BitrateKbps = 96
)

$ErrorActionPreference = "Stop"
$ApiBase = $ApiBase.TrimEnd("/")
if ($BitrateKbps -notin @(64, 96, 128, 160, 192, 256, 320)) {
  throw "BitrateKbpsは64, 96, 128, 160, 192, 256, 320のいずれかを指定してください。"
}

# MP3 is mandatory: check ffmpeg before requesting any audio from VOICEVOX.
$ffmpeg = Get-Command ffmpeg -ErrorAction SilentlyContinue
if (-not $ffmpeg) {
  throw "MP3生成に必要なffmpegが見つかりません。PowerShellで「winget install --id Gyan.FFmpeg.Shared -e」を実行し、PowerShellを開き直して「ffmpeg -version」を確認してください。MP3を作らずに続行することはできません。"
}
try {
  Invoke-RestMethod -Uri "$ApiBase/version" -TimeoutSec 3 | Out-Null
} catch {
  throw "VOICEVOX Engineに接続できません。VOICEVOXアプリを起動し、ローカルエンジン(http://127.0.0.1:50021)が利用できる状態にしてください。"
}
if (-not (Test-Path -LiteralPath $LessonsJson)) { throw "講義JSONが見つかりません: $LessonsJson" }

$lessonPack = Get-Content -LiteralPath $LessonsJson -Raw -Encoding UTF8 | ConvertFrom-Json
$lessons = @($lessonPack.lessons)
if ($lessons.Count -eq 0) { throw "講義JSONにlessonsがありません。" }
if ($LessonId) {
  $lessons = @($lessons | Where-Object { $_.id -eq $LessonId })
  if ($lessons.Count -eq 0) { throw "指定した講義IDがありません: $LessonId" }
}
if ($SpeakerId -lt 0) {
  $speakers = Invoke-RestMethod -Uri "$ApiBase/speakers" -TimeoutSec 15
  $firstStyle = $speakers | ForEach-Object { $_.styles } | Select-Object -First 1
  if (-not $firstStyle) { throw "VOICEVOXの話者スタイルを取得できませんでした。" }
  $SpeakerId = [int]$firstStyle.id
  Write-Host "既定の話者スタイルID: $SpeakerId"
}

New-Item -ItemType Directory -Force -Path $OutputDirectory | Out-Null
$tempDirectory = Join-Path ([System.IO.Path]::GetTempPath()) ("ai-hub-voicevox-" + [guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Force -Path $tempDirectory | Out-Null
$successCount = 0
try {
  foreach ($lesson in $lessons) {
    if ([string]::IsNullOrWhiteSpace([string]$lesson.script)) {
      Write-Warning "$($lesson.id): scriptが空のためスキップします。"
      continue
    }
    $id = [string]$lesson.id
    $tempWav = Join-Path $tempDirectory ($id + ".wav")
    $mp3Path = Join-Path $OutputDirectory ($id + ".mp3")
    Write-Host "MP3作成中: $id - $($lesson.title)"
    # Split the script into short chunks (VOICEVOX can return HTTP 500 for long single requests), then join the WAV parts.
    $pieces = @(([string]$lesson.script -split "(?<=。)|\r?\n") | Where-Object { $_.Trim() })
    $chunks = New-Object System.Collections.Generic.List[string]
    $buf = ''
    foreach ($piece in $pieces) {
      if ($buf.Length -gt 0 -and ($buf.Length + $piece.Length) -gt 120) { $chunks.Add($buf); $buf = '' }
      $buf += $piece
    }
    if ($buf.Length -gt 0) { $chunks.Add($buf) }
    $partFiles = @()
    $partNo = 0
    foreach ($chunk in $chunks) {
      $partNo++
      $partWav = Join-Path $tempDirectory ("{0}_{1:D3}.wav" -f $id, $partNo)
      $encodedText = [Uri]::EscapeDataString($chunk)
      $queryUri = "$ApiBase/audio_query?text=$encodedText&speaker=$SpeakerId"
      $query = Invoke-RestMethod -Method Post -Uri $queryUri -TimeoutSec 60
      $queryJson = $query | ConvertTo-Json -Depth 30
      Invoke-WebRequest -UseBasicParsing -Method Post -Uri "$ApiBase/synthesis?speaker=$SpeakerId" -ContentType "application/json" -Body ([Text.Encoding]::UTF8.GetBytes($queryJson)) -OutFile $partWav -TimeoutSec 300
      if (-not (Test-Path -LiteralPath $partWav) -or (Get-Item -LiteralPath $partWav).Length -lt 100) {
        throw "$id part $partNo failed."
      }
      $partFiles += $partWav
    }
    $listPath = Join-Path $tempDirectory ($id + "_list.txt")
    $listLines = @($partFiles | ForEach-Object { "file '" + ($_ -replace '\\', '/') + "'" })
    [IO.File]::WriteAllLines($listPath, $listLines, (New-Object Text.UTF8Encoding($false)))
    & $ffmpeg.Source -y -loglevel error -f concat -safe 0 -i $listPath -c copy $tempWav
    if (-not (Test-Path -LiteralPath $tempWav) -or (Get-Item -LiteralPath $tempWav).Length -lt 1000) {
      throw "$id の音声生成に失敗しました。VOICEVOXの状態を確認してください。"
    }
    & $ffmpeg.Source -y -loglevel error -i $tempWav -vn -codec:a libmp3lame -b:a "$($BitrateKbps)k" -ar 44100 $mp3Path
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $mp3Path) -or (Get-Item -LiteralPath $mp3Path).Length -lt 1000) {
      throw "$id のMP3作成に失敗しました。ffmpegの状態と空き容量を確認してください。"
    }
    Write-Host ("MP3保存: {0} ({1:N1} MB)" -f $mp3Path, ((Get-Item $mp3Path).Length / 1MB))
    $successCount++
  }
} finally {
  if (Test-Path -LiteralPath $tempDirectory) { Remove-Item -LiteralPath $tempDirectory -Recurse -Force }
}
if ($successCount -eq 0) { throw "MP3を1件も作成できませんでした。" }
Write-Host "完了。MP3を$successCount件作成しました。保存先: $OutputDirectory"
