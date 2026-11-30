# WindowsでVOICEVOX講義音声を作る

AI-HUBの日本語講義原稿（L01〜L32）を、Windows PC上のVOICEVOX EngineでWAVとMP3に変換する手順です。**MP3はすべての講義で必ず生成**します。音声生成はPC内で行い、有料APIは使いません。

## 1. VOICEVOXを準備

1. [VOICEVOX公式サイト](https://voicevox.hiroshiba.jp/)からWindows版を入手します。
2. インストールしてVOICEVOXアプリを起動します。
3. アプリを起動したままにします。標準設定ではローカルAPIが http://127.0.0.1:50021 で待ち受けます。
4. ブラウザで http://127.0.0.1:50021/version を開き、バージョン文字列が表示されることを確認します。

## 2. MP3生成の準備（初回のみ）

MP3変換には無料のffmpegを使います。Windows 10/11でwingetが使える場合、PowerShellで次を実行します。

    winget install --id Gyan.FFmpeg.Shared -e

インストール後、PowerShellをいったん閉じて開き直し、次で確認します。

    ffmpeg -version

バージョン情報が表示されれば準備完了です。認識されない場合は、Windowsを再起動するか、ffmpegのbinフォルダーがPATHに登録されているか確認してください。ffmpegがない状態では、スクリプトは音声生成を開始せず、エラーで停止します。MP3を作らずに先へ進むことはありません。

## 3. まずL01だけ生成する

リポジトリをWindows PCにクローンまたはダウンロードし、リポジトリ直下でPowerShellを開きます。

    Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
    .\scripts\voicevox-generate.ps1 -LessonId L01

生成先は次の2ファイルです。

- audio\lectures\voicevox\L01.wav（元音声）
- audio\lectures\voicevox\L01.mp3（公開・再生用、96 kbps）

MP3は毎回自動生成されます。`-ConvertToMp3` の指定は不要です。

## 4. 話者を選ぶ

最初の実行では、VOICEVOXが返す話者一覧の先頭のスタイルを仮選択します。声を選びたい場合はVOICEVOXアプリで好みの話者・スタイルを確認し、そのスタイルIDを指定します。

    .\scripts\voicevox-generate.ps1 -LessonId L01 -SpeakerId 数値ID

話者ごとの利用条件・商用利用可否・クレジット表記方法を必ず確認し、公開時はその話者の規約に従ってください。

## 5. 32講義を生成

L01の音質と読み方を確認してから、全講義を生成します。

    .\scripts\voicevox-generate.ps1

全講義についてWAVとMP3が必ず作られます。MP3変換を省略するオプションはありません。再生成時は同じIDのファイルが上書きされるので、必要なファイルは先にバックアップしてください。

## 6. AI-HUBへ音声を公開する

生成したファイルは、リポジトリ内の audio\lectures\voicevox\ に保存されます。AI-HUBのプレーヤーは、講義IDに対応するMP3を優先し、MP3だけを再生対象にします。WAVは元音声としてPCに保管し、公開・再生には使いません。

1. まずL01の音声を生成します。
2. 話者の利用条件・クレジット要件を確認します。
3. 公開してよい音声であることと、ファイル容量を確認します。
4. リポジトリ直下のPowerShellで `.scripts\publish-voicevox-audio.ps1 -LessonId L01` を実行します。ファイル容量を確認し、表示された確認で `Y` を入力すると、L01.mp3だけをGitへ追加してcommit・pushします。Git認証が求められた場合はGitHubの案内に従います。
6. 手動で行う場合はGitHub Desktopで `audio/lectures/voicevox/L01.mp3` だけを追加し、commit・pushしても構いません。WAVは公開不要です。
7. GitHub Pagesへの反映後、AI-HUBを再読み込みするとプレーヤーが音声を読み込みます。

32講義を一度に追加せず、最初はL01だけを公開して容量と利用条件を確認してください。音声ファイルは大きくなりやすいため、通常利用にはMP3を推奨します。WAVは元データ・編集用としてPCに保管できます。

## 7. オフライン保存と再生

プレーヤーの「📥 音声をオフライン保存」を押すと、公開済みのVOICEVOX MP3をこの端末のService Workerキャッシュへ保存します。存在しない音声ファイルはスキップし、保存できた件数を表示します。通常の「オフライン用データを保存・更新」ボタンとは別の操作です。

Service Workerのキャッシュはブラウザ内の保存領域であり、iPhoneの「ファイル」アプリやPCのダウンロードフォルダーへ音声ファイルをコピーする機能ではありません。iPhoneの画面ロック中・別アプリ利用中の継続再生は実機確認が必要です。

## トラブルシューティング

- 接続エラー：VOICEVOXアプリを起動し、ローカルエンジンが起動しているか確認します。
- ファイルが空・小さい：VOICEVOXのエラー表示、講義原稿、ディスク空き容量を確認します。
- MP3が作られない：ffmpegがPATHから実行できるか ffmpeg -version で確認します。
