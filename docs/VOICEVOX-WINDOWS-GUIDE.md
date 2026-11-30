# WindowsでVOICEVOX講義音声を作る

AI-HUBの日本語講義原稿（L01〜L32）を、Windows PC上のVOICEVOX EngineでWAV音声に変換する手順です。音声生成はPC内のローカルエンジンに対して行い、HeyGenなどの有料APIは使いません。

## 1. VOICEVOXを準備

1. [VOICEVOX公式サイト](https://voicevox.hiroshiba.jp/)からWindows版を入手します。
2. インストールしてVOICEVOXアプリを起動します。
3. アプリを起動したままにします。標準設定ではローカルAPIが http://127.0.0.1:50021 で待ち受けます。
4. ブラウザで http://127.0.0.1:50021/version を開き、バージョン文字列が表示されることを確認します。

## 2. まずL01だけ生成して試す

リポジトリをWindows PCにクローンまたはダウンロードし、リポジトリ直下でPowerShellを開きます。

    Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
    .\scripts\voicevox-generate.ps1 -LessonId L01

生成先は audio\lectures\voicevox\L01.wav です。ファイルを開いて、読み間違い、声の聞きやすさ、速度、音量を確認します。

## 3. 話者を選ぶ

最初の実行では、VOICEVOXが返す話者一覧の先頭のスタイルを仮選択します。声を選びたい場合はVOICEVOXアプリで好みの話者・スタイルを確認し、そのスタイルIDを指定します。

    .\scripts\voicevox-generate.ps1 -LessonId L01 -SpeakerId 数値ID

話者ごとの利用条件・商用利用可否・クレジット表記方法を必ず確認し、公開時はその話者の規約に従ってください。

## 4. 32講義を生成

L01の音質と読み方を確認してから、全講義を生成します。

    .\scripts\voicevox-generate.ps1

WAVは編集・確認に適した形式ですが容量が大きくなります。MP3も作る場合は、別途ffmpegを導入してPATHを通し、次を実行します。

    .\scripts\voicevox-generate.ps1 -ConvertToMp3

MP3変換後もWAVは残ります。再生成時は同じIDのファイルが上書きされるので、必要なファイルは先にバックアップしてください。

## 5. AI-HUBへ音声を公開する

生成したファイルは、リポジトリ内の audio\lectures\voicevox\ に保存されます。AI-HUBのプレーヤーは、講義IDに対応するMP3を優先し、MP3がなければWAVを探します。

1. まずL01の音声を生成します。
2. 話者の利用条件・クレジット要件を確認します。
3. 公開してよい音声であることと、ファイル容量を確認します。
4. GitHub Desktopなどで audio/lectures/voicevox/L01.mp3（またはL01.wav）をリポジトリへ追加し、commit・pushします。スクリプトは自動アップロードしません。
5. GitHub Pagesへの反映後、AI-HUBを再読み込みするとプレーヤーが音声を読み込みます。

32講義を一度に追加せず、最初はL01だけを公開して容量と利用条件を確認してください。音声ファイルは大きくなりやすいため、通常利用にはMP3を推奨します。WAVは元データ・編集用としてPCに保管できます。

## 6. オフライン保存と再生

プレーヤーの「📥 音声をオフライン保存」を押すと、公開済みのVOICEVOX MP3/WAVをこの端末のService Workerキャッシュへ保存します。存在しない音声ファイルはスキップし、保存できた件数を表示します。通常の「オフライン用データを保存・更新」ボタンとは別の操作です。

Service Workerのキャッシュはブラウザ内の保存領域であり、iPhoneの「ファイル」アプリやPCのダウンロードフォルダーへ音声ファイルをコピーする機能ではありません。iPhoneの画面ロック中・別アプリ利用中の継続再生は実機確認が必要です。

## トラブルシューティング

- 接続エラー：VOICEVOXアプリを起動し、ローカルエンジンが起動しているか確認します。
- ファイルが空・小さい：VOICEVOXのエラー表示、講義原稿、ディスク空き容量を確認します。
- MP3が作られない：ffmpegがPATHから実行できるか ffmpeg -version で確認します。
