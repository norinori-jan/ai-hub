# Publish a generated VOICEVOX MP3 to the AI-HUB Git repository.
[CmdletBinding()]
param(
  [Parameter(Mandatory=$true)]
  [ValidatePattern('^L[0-9]{2}$')]
  [string]$LessonId
)

$ErrorActionPreference = 'Stop'
$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$relativePath = "audio/lectures/voicevox/$LessonId.mp3"
$mp3Path = Join-Path $repoRoot ($relativePath -replace '/', '\\')

if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
  throw 'Gitが見つかりません。Git for WindowsまたはGitHub Desktopをインストールしてください。'
}
git -C $repoRoot rev-parse --is-inside-work-tree *> $null
if ($LASTEXITCODE -ne 0) { throw 'AI-HUBのGitリポジトリ内で実行してください。ZIP展開フォルダーでは実行できません。' }
if (-not (Test-Path -LiteralPath $mp3Path)) {
  throw "必須MP3がありません: $relativePath。先に voicevox-generate.ps1 -LessonId $LessonId を実行してください。"
}
$file = Get-Item -LiteralPath $mp3Path
if ($file.Length -lt 1000) { throw "MP3ファイルが小さすぎます: $($file.Length) bytes" }

Write-Host "登録対象: $relativePath"
Write-Host ("ファイルサイズ: {0:N2} MB" -f ($file.Length / 1MB))
Write-Host 'WAVや他の変更ファイルは追加しません。'
$answer = Read-Host 'このMP3をGitHubへcommit・pushしますか？ (Y/N)'
if ($answer -notmatch '^(Y|YES)$') { Write-Host '中止しました。ファイルは変更していません。'; exit 0 }

git -C $repoRoot add -- $relativePath
if ($LASTEXITCODE -ne 0) { throw 'git add に失敗しました。' }
git -C $repoRoot commit -m "Add VOICEVOX audio $LessonId"
if ($LASTEXITCODE -ne 0) { throw 'git commit に失敗しました。変更状態を確認してください。' }
$branch = git -C $repoRoot branch --show-current
if (-not $branch) { throw '現在のブランチを確認できません。' }
git -C $repoRoot push origin $branch
if ($LASTEXITCODE -ne 0) { throw 'pushに失敗しました。ネットワークとGitHub認証を確認し、commitは保持されているため再度pushしてください。' }
Write-Host "公開用MP3をGitHubへpushしました: $relativePath"
