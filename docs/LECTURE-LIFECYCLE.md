# 講義の入れ替え運用（新技術が出たら古い講義を更新・廃止する）

## 方針
- 講義IDは再利用しない。新しい講義は末尾の番号（L73以降）で追加する。
- 古い講義は削除ではなく、`knowledge-packs/archive/retired-lectures.json` に退避する（いつでも戻せる）。
- 台本の内容は、公式文書で確認してから更新する。法令・脅威・製品名は変わりやすいので、見直し間隔を短くする。

## 管理ファイル
- `knowledge-packs/lecture-lifecycle.json`：講義ごとの状態（current / needs-update）、最終確認日、見直し間隔（日）、メモ。法令・脅威・製品名を多く含む講義は90日、その他は180日。
- `scripts/lecture-review.ps1`：見直し期限が来た講義、要更新の講義を一覧する。確認済みの記録や、要更新の印付けもできる。
- `scripts/lecture-retire.ps1`：講義を退避し、MP3を削除し、キャッシュ版を上げる。既定は予行（何も変更しない）。`-Apply` で実行。コミットとpushは自分で行う。

## 流れ
1. 新技術・仕様変更・法令改正を見つけたら、影響する講義を探す。
2. 一覧を出す：`.\scripts\lecture-review.ps1`
3. 影響する講義に印を付ける：`.\scripts\lecture-review.ps1 -Flag L45 -Note "製品名が変更"`
4. 判断する。
   - 一部の修正で済む：台本（日本語と英語）を直し、MP3を作り直し、`-Mark L45` で確認済みにする。
   - 置き換える：新しい講義をL73以降に追加し、古い講義を退避する。
   - 不要になった：古い講義を退避する。
5. 退避の予行：`.\scripts\lecture-retire.ps1 -Id L45 -ReplacedBy L73 -Reason "理由"`
6. 実行：同じ命令に `-Apply` を付ける。その後、`git commit` と `git push origin HEAD`。
7. iPhoneはアプリを2回開き直し、「音声をオフライン保存」を押し直す。

## 注意
- 退避した講義の復元は、`retired-lectures.json` から該当の講義をコピーして `audio-lectures-ja.json` に戻し、MP3を作り直す。
- 他の講義の本文が退避した講義の番号を参照している場合（例：「第三十七講」）は、手作業で直す。
- 台本の内容は、更新のたびに一次情報（公式文書、公表資料）で確認する。
