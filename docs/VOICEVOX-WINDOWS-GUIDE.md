# WindowsでVOICEVOX講義音声をMP3で作る

AI-HUBの日本語講義原稿をWindows PC上のVOICEVOX Engineで音声化します。**今後の標準成果物はMP3です。WAVは変換用の一時ファイルとして内部で使用し、処理後に削除します。** 既存講義の音声変換は別工程で行い、新しく作成する音声は最初からこのMP3手順を使います。

## 1. VOICEVOXを準備

1. [VOICEVOX公式サイト](https://voicevox.hiroshiba.jp/)からWindows版を入手します。
2. インストールしてVOICEVOXアプリを起動します。
3. アプリを起動したままにします。標準設定ではローカルAPIは http://127.0.0.1:50021 です。
4. ブラウザで http://127.0.0.1:50021/version を開き、バージョン文字列が表示されることを確認します。

## 2. MP3作成の準備（初回のみ）

MP3エンコードには無料のffmpegを使います。Windows 10/11でwingetが使える場合、PowerShellで実行します。

    winget install --id Gyan.FFmpeg.Shared -e

インストール後、PowerShellを閉じて開き直し、次で確認します。

    ffmpeg -version

バージョン情報が表示されれば準備完了です。認識されない場合は、Windowsを再起動するか、ffmpegのbinフォルダーがPATHに登録されているか確認してください。ffmpegがない場合、スクリプトは音声生成前に停止します。WAVだけを作って完了する動作にはしません。

## 3. 新しい講義音声をMP3で作成

リポジトリをWindows PCにクローンまたはダウンロードし、リポジトリ直下でPowerShellを開きます。

    Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
    .\scripts\voicevox-generate.ps1 -LessonId L01

講義IDを省略すると、JSONに登録されている全講義を対象にします。

    .\scripts\voicevox-generate.ps1

作成される公開用ファイル：

    audio\lectures\voicevox\L01.mp3

標準ビットレートは96 kbpsです。必要に応じて次のように変更できます。

    .\scripts\voicevox-generate.ps1 -LessonId L01 -BitrateKbps 128

**保存先に残す成果物はMP3だけです。** VOICEVOX APIが返す音声を一時WAVにし、ffmpegでMP3へ変換した後、一時WAVは自動削除されます。

## 4. 話者を指定する

最初の実行ではVOICEVOXが返す話者一覧の先頭スタイルを仮選択します。声を選びたい場合はVOICEVOXアプリで話者・スタイルを確認し、そのスタイルIDを指定します。

    .\scripts\voicevox-generate.ps1 -LessonId L01 -SpeakerId 数値ID

話者ごとの利用条件・商用利用可否・クレジット表記方法を必ず確認し、公開時はその話者の規約に従ってください。

**公開する前に、使うキャラクターの利用規約とクレジット条件を確認してください。** 現在使っている話者は「四国めたん（スタイルID 2）」で、クレジット表記は「音声：VOICEVOX:四国めたん」です。話者を変えた場合は、index.html の定数 `VOICE_CREDIT`（音声プレーヤーのスクリプト内）とREADMEの表記も変更してください。

## 5. MP3をAI-HUBへ登録

1. 生成された audio/lectures/voicevox/L01.mp3 を再生して内容を確認します。
2. 話者の利用条件・クレジット要件を確認します。
3. GitHub Desktopで audio/lectures/voicevox/L01.mp3 だけを追加し、commit・pushします。WAVは登録しません。
4. GitHub Pagesへの反映後、AI-HUBを再読み込みします。プレーヤーは講義IDに対応するMP3を優先して読み込みます。

Gitのコマンド操作に慣れている場合は、リポジトリ直下で次を使えます。

    git add audio/lectures/voicevox/L01.mp3
    git commit -m "Add L01 lecture MP3"
    git push

公開リポジトリに登録する前に、音声の利用条件とファイルサイズを確認してください。

## 6. 既存講義の音声について

L01〜L32の既存原稿はそのまま維持します。過去の音声が未変換でも問題ありません。今後新しく作る講義音声はMP3を標準とし、既存講義のMP3化は別途、順番に進めます。

## 7. オフライン保存と再生

AI-HUBのプレーヤーにある音声オフライン保存操作で、公開済みMP3を端末のService Workerキャッシュへ保存します。これは端末の「ファイル」アプリやダウンロードフォルダーへコピーする機能ではありません。iPhoneの画面ロック中・別アプリ利用中の継続再生は実機確認が必要です。

## トラブルシューティング

- 接続エラー：VOICEVOXアプリを起動し、ローカルエンジンが利用できるか確認します。
- MP3が作られない：ffmpeg -version が成功するか、ディスク空き容量があるか確認します。
- 話者を変えたい：VOICEVOXの話者スタイルIDを -SpeakerId に指定します。
