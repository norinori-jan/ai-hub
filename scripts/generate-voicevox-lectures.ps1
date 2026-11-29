[CmdletBinding()]
param(
  [string]$InputJson = (Join-Path $PSScriptRoot "..\knowledge-packs\audio-lectures-ja.json"),
  [string]$OutputDir = (Join-Path $PSScriptRoot "..\audio\voicevox"),
  [int]$SpeakerId = 0,
  [switch]$SkipExisting,
  [switch]$ConvertToMp3
)

$ErrorActionPreference = "Stop"
$BaseUrl = "http://127.0.0.1:50021"

Write-Host ""
Write-Host "AI-HUB VOICEVOX 講義音声生成" -ForegroundColor Cyan
Write-Host "入力: $InputJson"
Write-Host "出力: $OutputDir"
Write-Host ""

if (-not (Test-Path -LiteralPath $InputJson)) {
  throw "講義JSONが見つかりません: $InputJson"
}

try {
  $speakers = Invoke-RestMethod -Uri "$BaseUrl/speakers" -Method Get -TimeoutSec 15
} catch {
  throw "VOICEVOXエンジンに接続できません。VOICEVOXアプリを起動してから再実行してください。詳細: $($_.Exception.Message)"
}

$voiceChoices = @()
foreach ($speaker in $speakers) {
  foreach ($style in $speaker.styles) {
    $voiceChoices += [pscustomobject]@{
      Id = [int]$style.id
      Name = [string]$speaker.name
      Style = [string]$style.name
    }
  }
}

if ($SpeakerId -eq 0) {
  Write-Host "利用できる音声:" -ForegroundColor Yellow
  for ($i = 0; $i -lt $voiceChoices.Count; $i++) {
    Write-Host ("{0,2}. {1} / {2} (speaker_id={3})" -f ($i + 1), $voiceChoices[$i].Name, $voiceChoices[$i].Style, $voiceChoices[$i].Id)
  }
  $choice = Read-Host "使う音声の番号を入力してください"
  $number = 0
  if (-not [int]::TryParse($choice, [ref]$number) -or $number -lt 1 -or $number -gt $voiceChoices.Count) {
    throw "音声の番号が正しくありません。"
  }
  $SpeakerId = $voiceChoices[$number - 1].Id
}
$selectedVoice = $voiceChoices | Where-Object { $_.Id -eq $SpeakerId } | Select-Object -First 1
if (-not $selectedVoice) { throw "speaker_id=$SpeakerId は現在のVOICEVOXで見つかりません。" }

Write-Host ""
Write-Host ("選択音声: {0} / {1} (ID: {2})" -f $selectedVoice.Name, $selectedVoice.Style, $SpeakerId) -ForegroundColor Green
Write-Host "音声キャラクターごとの利用規約・クレジット条件を必ず確認してください。" -ForegroundColor Yellow

$data = Get-Content -LiteralPath $InputJson -Raw -Encoding UTF8 | ConvertFrom-Json
$lessons = @($data.lessons)
if ($lessons.Count -eq 0) { throw "講義データがありません。" }

New-Item -ItemType Directory -Path $OutputDir -Force | Out-Null
$manifest = @()
$done = 0
$failed = 0

foreach ($lesson in $lessons) {
  $done++
  $safeTitle = ([string]$lesson.title -replace '[\\/:*?"<>|]', '_').Trim()
  $baseName = "{0}_{1}" -f $lesson.id, $safeTitle
  $wavPath = Join-Path $OutputDir ($baseName + ".wav")
  $mp3Path = Join-Path $OutputDir ($baseName + ".mp3")

  if ($SkipExisting -and ((Test-Path -LiteralPath $wavPath) -or (Test-Path -LiteralPath $mp3Path))) {
    Write-Host ("[{0}/{1}] 既存ファイルをスキップ: {2}" -f $done, $lessons.Count, $lesson.id) -ForegroundColor DarkGray
    continue
  }

  try {
    $text = [string]$lesson.script
    if ([string]::IsNullOrWhiteSpace($text)) { throw "講義本文が空です。" }

    Write-Progress -Activity "講義音声を生成中" -Status "$($lesson.id) $($lesson.title)" -PercentComplete ([int](100 * $done / $lessons.Count))
    Write-Host ("[{0}/{1}] 生成中: {2}" -f $done, $lessons.Count, $lesson.title)

    $encodedText = [Uri]::EscapeDataString($text)
    $queryUrl = "$BaseUrl/audio_query?text=$encodedText&speaker=$SpeakerId"
    $query = Invoke-RestMethod -Uri $queryUrl -Method Post -TimeoutSec 120
    $queryJson = $query | ConvertTo-Json -Depth 100
    Invoke-WebRequest -Uri "$BaseUrl/synthesis?speaker=$SpeakerId" -Method Post -ContentType "application/json" -Body ([System.Text.Encoding]::UTF8.GetBytes($queryJson)) -OutFile $wavPath -TimeoutSec 300 | Out-Null

    if (-not (Test-Path -LiteralPath $wavPath) -or (Get-Item -LiteralPath $wavPath).Length -lt 1000) {
      throw "WAVファイルが正しく作成されませんでした。"
    }

    $actualPath = $wavPath
    if ($ConvertToMp3) {
      $ffmpeg = Get-Command ffmpeg -ErrorAction SilentlyContinue
      if ($ffmpeg) {
        & $ffmpeg.Source -y -i $wavPath -codec:a libmp3lame -b:a 96k $mp3Path 2>&1 | Out-Null
        if ($LASTEXITCODE -eq 0 -and (Test-Path -LiteralPath $mp3Path)) {
          $actualPath = $mp3Path
        } else {
          Write-Warning "MP3変換に失敗しました。WAVは保存済みです: $wavPath"
        }
      } else {
        Write-Warning "ffmpegが見つかりません。WAVで保存しました。MP3変換は後から実行できます。"
      }
    }

    $manifest += [pscustomobject]@{
      id = $lesson.id
      title = $lesson.title
      file = [IO.Path]::GetFileName($actualPath)
      format = [IO.Path]::GetExtension($actualPath).TrimStart(".")
      speaker_id = $SpeakerId
      speaker_name = $selectedVoice.Name
      speaker_style = $selectedVoice.Style
      bytes = (Get-Item -LiteralPath $actualPath).Length
      generated_at = (Get-Date).ToString("o")
    }
    Write-Host ("  保存: {0}" -f $actualPath) -ForegroundColor Green
  } catch {
    $failed++
    Write-Warning ("{0} の生成に失敗: {1}" -f $lesson.id, $_.Exception.Message)
  }
}

Write-Progress -Activity "講義音声を生成中" -Completed
$manifestPath = Join-Path $OutputDir "audio-manifest.json"
$manifest | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath $manifestPath -Encoding UTF8

Write-Host ""
Write-Host "生成処理が終了しました。" -ForegroundColor Cyan
Write-Host ("成功: {0} / 失敗: {1} / 対象: {2}" -f $manifest.Count, $failed, $lessons.Count)
Write-Host "一覧: $manifestPath"
Write-Host "注意: 公開・配布前に選択した音声キャラクターの利用規約とクレジット条件を確認してください。"
