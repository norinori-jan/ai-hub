# AI-HUB VOICEVOX lecture audio generator
# Requires: Windows PowerShell 5.1+ and the official VOICEVOX app/engine running locally.
[CmdletBinding()]
param(
  [string]$LessonsJson = (Join-Path $PSScriptRoot "..\knowledge-packs\audio-lectures-ja.json"),
  [string]$OutputDirectory = (Join-Path $PSScriptRoot "..\audio\lectures\voicevox"),
  [string]$ApiBase = "http://127.0.0.1:50021",
  [string]$LessonId = "",
  [int]$SpeakerId = -1,
  [switch]$ConvertToMp3
)

$ErrorActionPreference = "Stop"
$ApiBase = $ApiBase.TrimEnd("/")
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
$ffmpeg = Get-Command ffmpeg -ErrorAction SilentlyContinue

foreach ($lesson in $lessons) {
  if ([string]::IsNullOrWhiteSpace([string]$lesson.script)) {
    Write-Warning "$($lesson.id): scriptが空のためスキップします。"
    continue
  }
  $id = [string]$lesson.id
  $wavPath = Join-Path $OutputDirectory ($id + ".wav")
  $mp3Path = Join-Path $OutputDirectory ($id + ".mp3")
  $encodedText = [Uri]::EscapeDataString([string]$lesson.script)
  $queryUri = "$ApiBase/audio_query?text=$encodedText&speaker=$SpeakerId"
  Write-Host "音声生成中: $id - $($lesson.title)"
  $query = Invoke-RestMethod -Method Post -Uri $queryUri -TimeoutSec 60
  $queryJson = $query | ConvertTo-Json -Depth 30
  Invoke-WebRequest -UseBasicParsing -Method Post -Uri "$ApiBase/synthesis?speaker=$SpeakerId" -ContentType "application/json" -Body ([Text.Encoding]::UTF8.GetBytes($queryJson)) -OutFile $wavPath -TimeoutSec 180
  if (-not (Test-Path -LiteralPath $wavPath) -or (Get-Item -LiteralPath $wavPath).Length -lt 1000) {
    throw "$id のWAV生成に失敗した可能性があります。ファイルを確認してください。"
  }
  Write-Host ("保存: {0} ({1:N1} MB)" -f $wavPath, ((Get-Item $wavPath).Length / 1MB))
  if ($ConvertToMp3) {
    if (-not $ffmpeg) {
      Write-Warning "ffmpegが見つからないためMP3変換をスキップします。WAVは保存済みです。"
    } else {
      & $ffmpeg.Source -y -i $wavPath -codec:a libmp3lame -b:a 96k $mp3Path
      if ($LASTEXITCODE -ne 0) { throw "$id のMP3変換に失敗しました。" }
      Write-Host "MP3保存: $mp3Path"
    }
  }
}
Write-Host "完了。生成ファイルは $OutputDirectory にあります。"
