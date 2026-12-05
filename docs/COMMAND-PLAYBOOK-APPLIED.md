# 応用編 コマンド集

講義 L65〜L72 と連動。**[読取]** は状態を見るだけ、**[変更]** は取り消しにくい操作です。内容は一般的な参考情報で、実環境では公式文書と社内手順を優先し、権限のある範囲で実行してください。出力に個人情報が含まれる場合は保存先を制限します。

## A 初動・証拠保全

最初の1時間。まず記録と保全。消さない、変えない。（講義：L53 L62 L10）

### 現在時刻と実行者を記録（UTC） [読取]

- 環境：PowerShell
- 見るところ：すべての記録の起点。時刻のずれ（タイムゾーン）を後で比べられるようにする。
- 関連講義：L53 初動｜個人情報の流出が分かった最初の一時間

```
Get-Date -Format o; (Get-Date).ToUniversalTime().ToString("o"); whoami; hostname
```

### ファイルのハッシュを記録 [読取]

- 環境：PowerShell
- 見るところ：証拠が後で変わっていないことを示す。
- 関連講義：L53 初動｜個人情報の流出が分かった最初の一時間、L54 調査｜何を、どの順に調べるのか

```
Get-FileHash -Algorithm SHA256 .\対象ファイル | Format-List
```

### ファイルのハッシュを記録 [読取]

- 環境：Linux
- 見るところ：同上。コピーを取ったら、元とコピーの両方を記録。
- 関連講義：L53 初動｜個人情報の流出が分かった最初の一時間、L54 調査｜何を、どの順に調べるのか

```
date -u; sha256sum 対象ファイル
```

### 証拠保全スクリプト（読み取り専用） [読取]

- 環境：PowerShell
- 見るところ：Windowsの基本情報・ログ・通信・自動起動を、フォルダにまとめ、ハッシュ一覧も作る。
- 関連講義：L53 初動｜個人情報の流出が分かった最初の一時間、L54 調査｜何を、どの順に調べるのか、L62 総合演習｜夜間に、流出の連絡が届いたら

```
.\scripts\collect-evidence-readonly.ps1
```

## B Windowsの調査

イベントログ、プロセス、通信、自動起動の確認。（講義：L21 L53 L54 L57）

### 失敗したログオンの多い送信元（24時間） [読取]

- 環境：PowerShell
- 見るところ：同じ送信元から大量の失敗なら、総当たりや不正な試行の疑い。管理者権限が必要。
- 関連講義：L21 Windowsイベントログ｜原因の時系列を追う、L54 調査｜何を、どの順に調べるのか

```
Get-WinEvent -FilterHashtable @{LogName="Security";Id=4625;StartTime=(Get-Date).AddHours(-24)} | Group-Object { $_.Properties[19].Value } | Sort-Object Count -Descending | Select-Object -First 10 Count,Name
```

### 成功したログオン（種類と送信元） [読取]

- 環境：PowerShell
- 見るところ：Type 10（リモート）、普段と違う時間・送信元に注目。
- 関連講義：L21 Windowsイベントログ｜原因の時系列を追う、L54 調査｜何を、どの順に調べるのか

```
Get-WinEvent -FilterHashtable @{LogName="Security";Id=4624;StartTime=(Get-Date).AddHours(-24)} | Select-Object -First 50 TimeCreated,@{n="User";e={$_.Properties[5].Value}},@{n="Type";e={$_.Properties[8].Value}},@{n="From";e={$_.Properties[18].Value}}
```

### ログが消されていないか [読取]

- 環境：PowerShell
- 見るところ：1102はセキュリティログの消去、104はシステムログの消去。出たら重大な兆候。
- 関連講義：L21 Windowsイベントログ｜原因の時系列を追う、L54 調査｜何を、どの順に調べるのか、L57 不正アクセスとランサムウェア｜封じ込めと復旧の現実

```
Get-WinEvent -FilterHashtable @{LogName="Security";Id=1102} -MaxEvents 5; Get-WinEvent -FilterHashtable @{LogName="System";Id=104} -MaxEvents 5
```

### 新しく作られたサービス [読取]

- 環境：PowerShell
- 見るところ：見覚えのないサービスや、不自然な場所の実行ファイルは要確認。
- 関連講義：L21 Windowsイベントログ｜原因の時系列を追う、L57 不正アクセスとランサムウェア｜封じ込めと復旧の現実

```
Get-WinEvent -FilterHashtable @{LogName="System";Id=7045;StartTime=(Get-Date).AddDays(-7)} | Select-Object TimeCreated,@{n="Service";e={$_.Properties[0].Value}},@{n="Path";e={$_.Properties[1].Value}}
```

### 確立している通信とプロセス [読取]

- 環境：PowerShell
- 見るところ：見覚えのない外部への通信と、その持ち主のプロセス。
- 関連講義：L02 ネットワーク基礎｜IP・DNS・経路・ポート、L54 調査｜何を、どの順に調べるのか、L57 不正アクセスとランサムウェア｜封じ込めと復旧の現実

```
Get-NetTCPConnection -State Established | Select-Object LocalPort,RemoteAddress,RemotePort,@{n="Proc";e={(Get-Process -Id $_.OwningProcess -ErrorAction SilentlyContinue).ProcessName}} | Sort-Object RemoteAddress
```

### 管理者グループの一覧 [読取]

- 環境：PowerShell
- 見るところ：見覚えのない管理者が追加されていないか。
- 関連講義：L04 Active Directory｜認証・権限・グループの切り分け、L54 調査｜何を、どの順に調べるのか

```
Get-LocalGroupMember -Group Administrators
```

### 自動起動の予定タスク [読取]

- 環境：PowerShell
- 見るところ：攻撃者が居座るために使う場所の一つ。
- 関連講義：L57 不正アクセスとランサムウェア｜封じ込めと復旧の現実

```
Get-ScheduledTask | Where-Object State -ne Disabled | Select-Object TaskPath,TaskName,@{n="Run";e={$_.Actions.Execute}}
```

### ログオン時に自動実行される項目 [読取]

- 環境：PowerShell
- 見るところ：不審なプログラムの登録を探す。
- 関連講義：L57 不正アクセスとランサムウェア｜封じ込めと復旧の現実

```
Get-ItemProperty "HKLM:\Software\Microsoft\Windows\CurrentVersion\Run","HKCU:\Software\Microsoft\Windows\CurrentVersion\Run" -ErrorAction SilentlyContinue
```

### Defenderの検出履歴と状態 [読取]

- 環境：PowerShell
- 見るところ：検出が出ていないか、定義が最新か。
- 関連講義：L31 セキュリティ運用｜脆弱性・EDR・証拠保全、L57 不正アクセスとランサムウェア｜封じ込めと復旧の現実

```
Get-MpThreatDetection | Select-Object -First 20 InitialDetectionTime,ThreatID,Resources; Get-MpComputerStatus | Select-Object AMRunningMode,AntivirusSignatureLastUpdated
```

### シャドウコピー（復元の手がかり）の確認 [読取]

- 環境：PowerShell
- 見るところ：ランサムウェアはこれを消すことがある。無ければ復旧の手がかりが減る。管理者権限。
- 関連講義：L09 バックアップと災害復旧｜RPO・RTO・復元検証、L57 不正アクセスとランサムウェア｜封じ込めと復旧の現実

```
vssadmin list shadows
```

## C Linuxの調査

ログイン履歴、通信、プロセス、変更されたファイル。（講義：L15 L23 L54 L57）

### ログイン履歴 [読取]

- 環境：Linux
- 見るところ：見覚えのない時間・送信元のログイン。
- 関連講義：L15 Linuxサーバー｜プロセス・ディスク・ログ、L23 Linux実務｜ユーザー・権限・systemd・ログ、L54 調査｜何を、どの順に調べるのか

```
last -a | head -30; who
```

### 失敗したログインの多い送信元 [読取]

- 環境：Linux
- 見るところ：ログの場所は配布元で違う（/var/log/secure など）。
- 関連講義：L23 Linux実務｜ユーザー・権限・systemd・ログ、L54 調査｜何を、どの順に調べるのか

```
sudo grep "Failed password" /var/log/auth.log | awk '{print $(NF-3)}' | sort | uniq -c | sort -nr | head
```

### sshdのログ（24時間） [読取]

- 環境：Linux
- 見るところ：サービス名は sshd のこともある。
- 関連講義：L23 Linux実務｜ユーザー・権限・systemd・ログ、L54 調査｜何を、どの順に調べるのか

```
sudo journalctl -u ssh --since "24 hours ago" --no-pager | tail -100
```

### 待ち受けと通信の一覧 [読取]

- 環境：Linux
- 見るところ：想定外のポートで待ち受けていないか、外部との通信は何か。
- 関連講義：L02 ネットワーク基礎｜IP・DNS・経路・ポート、L15 Linuxサーバー｜プロセス・ディスク・ログ、L54 調査｜何を、どの順に調べるのか

```
sudo ss -tunap
```

### プロセスの親子関係 [読取]

- 環境：Linux
- 見るところ：不審なプロセスと、その親。
- 関連講義：L15 Linuxサーバー｜プロセス・ディスク・ログ、L57 不正アクセスとランサムウェア｜封じ込めと復旧の現実

```
ps auxf | head -60
```

### 直近1日に変更されたファイル [読取]

- 環境：Linux
- 見るところ：大量に変更されていれば、暗号化や持ち出しの兆候。重いので時間帯に注意。
- 関連講義：L57 不正アクセスとランサムウェア｜封じ込めと復旧の現実

```
sudo find / -xdev -type f -mtime -1 2>/dev/null | head -100
```

### 定期実行の確認 [読取]

- 環境：Linux
- 見るところ：不審な定期実行の登録。
- 関連講義：L23 Linux実務｜ユーザー・権限・systemd・ログ、L57 不正アクセスとランサムウェア｜封じ込めと復旧の現実

```
crontab -l; ls /etc/cron.* ; systemctl list-timers --all
```

## D ネットワーク・DNS・証明書

通じない、遅い、証明書の期限。事実を一つずつ確認。（講義：L02 L13 L14 L16 L41 L42 L43）

### ポートの疎通確認 [読取]

- 環境：PowerShell
- 見るところ：TcpTestSucceeded が False なら、経路かファイアウォール。
- 関連講義：L02 ネットワーク基礎｜IP・DNS・経路・ポート、L14 VLAN・ルーティング・ファイアウォール、L16 HTTP・TLS・API｜Web通信の仕組み

```
Test-NetConnection 宛先ホスト -Port 443
```

### 名前解決の確認 [読取]

- 環境：PowerShell
- 見るところ：社内DNSと外部DNSで答えが違えば、DNS設定の問題。
- 関連講義：L13 DNS・DHCP｜名前解決とIPアドレス、L43 クラウド接続｜専用線・VPN・名前解決・経路

```
Resolve-DnsName 名前 -Type A; Resolve-DnsName 名前 -Type A -Server 8.8.8.8
```

### 経路の確認 [読取]

- 環境：PowerShell
- 見るところ：行きの経路。帰りの経路は、相手側でも確認する。
- 関連講義：L14 VLAN・ルーティング・ファイアウォール、L41 ルーティング｜静的経路・OSPF・BGPの基礎

```
Get-NetRoute | Sort-Object RouteMetric | Select-Object -First 20 DestinationPrefix,NextHop,InterfaceAlias; tracert 宛先
```

### 経路の確認 [読取]

- 環境：Linux
- 見るところ：IPv6の経路も、同じ要領で確認。
- 関連講義：L14 VLAN・ルーティング・ファイアウォール、L41 ルーティング｜静的経路・OSPF・BGPの基礎、L42 IPv6｜アドレス・近隣探索・移行の考え方

```
ip route; ip -6 route; ip addr; traceroute 宛先
```

### 証明書の期限と発行元 [読取]

- 環境：Linux
- 見るところ：期限切れ、名前の不一致、中間証明書の不足。
- 関連講義：L16 HTTP・TLS・API｜Web通信の仕組み

```
echo | openssl s_client -connect 宛先:443 -servername 宛先 2>/dev/null | openssl x509 -noout -dates -subject -issuer
```

### HTTPの応答の確認 [読取]

- 環境：Linux
- 見るところ：状態コードと応答時間。ヘッダーの詳細は -I のみで。
- 関連講義：L16 HTTP・TLS・API｜Web通信の仕組み

```
curl -sS -I -o /dev/null -w "%{http_code} %{time_total}s\n" https://宛先/
```

### IPv6の疎通 [読取]

- 環境：Linux
- 見るところ：近隣探索の表。ICMPv6を止めていないか。
- 関連講義：L42 IPv6｜アドレス・近隣探索・移行の考え方

```
ping -6 -c 4 宛先; ip -6 neigh
```

## E AD・Microsoft 365・Entra

アカウント、権限、サインイン、受信ルール。（講義：L04 L24 L44 L45 L46）

### 90日以上使われていないアカウント [読取]

- 環境：PowerShell
- 見るところ：退職者や不要なアカウントの整理候補。
- 関連講義：L04 Active Directory｜認証・権限・グループの切り分け、L24 Active Directory｜Kerberos・LDAP・SSO・MFA、L44 Microsoft 365管理｜テナント・ライセンス・管理者権限

```
Search-ADAccount -AccountInactive -TimeSpan 90.00:00:00 -UsersOnly | Select-Object Name,LastLogonDate,Enabled
```

### 特権グループの構成員 [読取]

- 環境：PowerShell
- 見るところ：想定外の構成員がいないか。
- 関連講義：L04 Active Directory｜認証・権限・グループの切り分け、L24 Active Directory｜Kerberos・LDAP・SSO・MFA、L36 クラウドIAM｜ロール・最小権限・監査ログ

```
Get-ADGroupMember "Domain Admins" -Recursive | Select-Object Name,SamAccountName
```

### パスワードが無期限のアカウント [読取]

- 環境：PowerShell
- 見るところ：サービスアカウント以外は見直し候補。
- 関連講義：L04 Active Directory｜認証・権限・グループの切り分け、L24 Active Directory｜Kerberos・LDAP・SSO・MFA

```
Get-ADUser -Filter 'PasswordNeverExpires -eq $true' -Properties PasswordNeverExpires | Select-Object Name,Enabled
```

### ADの複製状態 [読取]

- 環境：PowerShell
- 見るところ：失敗が出ていれば、認証や設定反映の問題につながる。
- 関連講義：L04 Active Directory｜認証・権限・グループの切り分け、L24 Active Directory｜Kerberos・LDAP・SSO・MFA

```
repadmin /replsummary; dcdiag /q
```

### Entraのサインイン失敗（KQL） [読取]

- 環境：KQL
- 見るところ：Log AnalyticsやSentinelで実行。特定の人・IPへの集中を見る。
- 関連講義：L45 Entra ID｜条件付きアクセス・多要素認証・ゲスト、L54 調査｜何を、どの順に調べるのか

```
SigninLogs
| where TimeGenerated > ago(24h)
| where ResultType != 0
| summarize Failures=count() by UserPrincipalName, IPAddress, ResultType
| top 20 by Failures
```

### 受信ルールの追加・変更（KQL） [読取]

- 環境：KQL
- 見るところ：外部への自動転送ルールは、情報を抜き取る典型的な手口。
- 関連講義：L44 Microsoft 365管理｜テナント・ライセンス・管理者権限、L45 Entra ID｜条件付きアクセス・多要素認証・ゲスト、L56 最も多い現実｜誤送信・誤公開・設定ミス

```
OfficeActivity
| where TimeGenerated > ago(7d)
| where Operation in ("New-InboxRule","Set-InboxRule","UpdateInboxRules")
| project TimeGenerated, UserId, Operation, ClientIP, Parameters
```

### 自動転送の受信ルール（Exchange Online） [読取]

- 環境：PowerShell
- 見るところ：Exchange Online PowerShellに接続して実行。
- 関連講義：L44 Microsoft 365管理｜テナント・ライセンス・管理者権限、L56 最も多い現実｜誤送信・誤公開・設定ミス

```
Get-InboxRule -Mailbox 対象者 | Where-Object { $_.ForwardTo -or $_.ForwardAsAttachmentTo -or $_.RedirectTo } | Select-Object Name,ForwardTo,RedirectTo,Enabled
```

### メッセージトレース（誤送信の追跡） [読取]

- 環境：PowerShell
- 見るところ：名前や仕様は更新される（Get-MessageTraceV2 など）。最新の公式文書で確認する。
- 関連講義：L44 Microsoft 365管理｜テナント・ライセンス・管理者権限、L56 最も多い現実｜誤送信・誤公開・設定ミス

```
Get-MessageTrace -SenderAddress 送信者 -StartDate (Get-Date).AddDays(-2) -EndDate (Get-Date) | Select-Object Received,RecipientAddress,Subject,Status
```

### 端末の準拠状況（Graph） [読取]

- 環境：PowerShell
- 見るところ：Microsoft Graph PowerShell に、必要な権限で接続。
- 関連講義：L46 Intune｜端末管理・準拠性・Autopilot

```
Get-MgDeviceManagementManagedDevice -All | Select-Object DeviceName,OperatingSystem,ComplianceState,LastSyncDateTime | Sort-Object LastSyncDateTime
```

## F クラウド（AWS・Azure）

公開設定、操作履歴、権限。設定ミスの確認。（講義：L35 L36 L56）

### S3バケットの公開状態 [読取]

- 環境：AWS CLI
- 見るところ：公開されていないか。誤公開の確認。
- 関連講義：L35 クラウド基礎｜責任共有モデル・ネットワーク・可用性、L36 クラウドIAM｜ロール・最小権限・監査ログ、L56 最も多い現実｜誤送信・誤公開・設定ミス

```
aws s3api get-public-access-block --bucket バケット名
aws s3api get-bucket-policy-status --bucket バケット名
```

### コンソールへのログイン履歴 [読取]

- 環境：AWS CLI
- 見るところ：普段と違う場所・時間のログイン。
- 関連講義：L36 クラウドIAM｜ロール・最小権限・監査ログ、L54 調査｜何を、どの順に調べるのか

```
aws cloudtrail lookup-events --lookup-attributes AttributeKey=EventName,AttributeValue=ConsoleLogin --max-results 20
```

### アクセスキーの一覧と状態 [読取]

- 環境：AWS CLI
- 見るところ：使われていない古いキーは整理候補。キーの値自体は表示されない。
- 関連講義：L36 クラウドIAM｜ロール・最小権限・監査ログ

```
aws iam list-access-keys --user-name ユーザー名
aws iam get-access-key-last-used --access-key-id キーID
```

### Azureの操作履歴（1日） [読取]

- 環境：Azure CLI
- 見るところ：誰がいつ何を変更したか。
- 関連講義：L35 クラウド基礎｜責任共有モデル・ネットワーク・可用性、L36 クラウドIAM｜ロール・最小権限・監査ログ、L54 調査｜何を、どの順に調べるのか

```
az monitor activity-log list --offset 1d --max-events 50 --output table
```

### Azureのロール割り当て [読取]

- 環境：Azure CLI
- 見るところ：広すぎる権限（所有者など）がないか。
- 関連講義：L36 クラウドIAM｜ロール・最小権限・監査ログ

```
az role assignment list --all --output table
```

### ストレージの公開設定 [読取]

- 環境：Azure CLI
- 見るところ：true なら匿名アクセスを許す設定。
- 関連講義：L35 クラウド基礎｜責任共有モデル・ネットワーク・可用性、L56 最も多い現実｜誤送信・誤公開・設定ミス

```
az storage account show --name アカウント名 --query allowBlobPublicAccess
```

## G Git・コンテナ・Kubernetes

鍵の混入、コンテナの状態、権限。（講義：L33 L34 L37 L38）

### 履歴に混入した秘密の検索 [読取]

- 環境：Git
- 見るところ：見つけたら、履歴の書き換えより先に、鍵を無効化・再発行する。
- 関連講義：L37 Git実務｜ブランチ・コミット・レビュー・復旧、L38 CI/CD｜自動テスト・成果物・安全なリリース

```
git log --all --oneline -S"password" | head
git log --all -p -G"AKIA[0-9A-Z]{16}" | head -50
```

### コンテナの状態とログ [読取]

- 環境：Docker
- 見るところ：終了コード、再起動の回数、直近のエラー。
- 関連講義：L33 コンテナ基礎｜Dockerイメージ・コンテナ・ネットワーク

```
docker ps -a
docker logs --tail 100 コンテナ名
docker inspect コンテナ名 | head -80
docker stats --no-stream
```

### Podの状態と原因 [読取]

- 環境：Kubernetes
- 見るところ：再起動の理由、イメージ取得の失敗、リソース不足。
- 関連講義：L34 Kubernetes｜Pod・Service・Deploymentの障害調査

```
kubectl get pods -A -o wide
kubectl describe pod Pod名 -n 名前空間
kubectl logs Pod名 -n 名前空間 --previous
kubectl get events -A --sort-by=.lastTimestamp | tail -30
```

### 自分に許された操作の確認 [読取]

- 環境：Kubernetes
- 見るところ：権限が広すぎないか。
- 関連講義：L34 Kubernetes｜Pod・Service・Deploymentの障害調査、L36 クラウドIAM｜ロール・最小権限・監査ログ

```
kubectl auth can-i --list -n 名前空間
```

## H データベース

接続、待機、ロック、アクセス。（講義：L05 L25 L26 L27）

### PostgreSQLの接続とクエリの状況 [読取]

- 環境：SQL
- 見るところ：長時間の処理、想定外の接続元。
- 関連講義：L05 データベース｜遅延・ロック・接続エラー、L26 データベース性能分析｜実行計画・索引・ロック

```
SELECT pid, usename, client_addr, state, query_start, left(query,80) AS q FROM pg_stat_activity ORDER BY query_start;
```

### SQL Serverのセッション [読取]

- 環境：SQL
- 見るところ：想定外のログインや接続元。
- 関連講義：L05 データベース｜遅延・ロック・接続エラー、L26 データベース性能分析｜実行計画・索引・ロック

```
SELECT session_id, login_name, host_name, status, last_request_start_time FROM sys.dm_exec_sessions WHERE is_user_process = 1;
```

### MySQLのプロセス一覧 [読取]

- 環境：SQL
- 見るところ：長く待っているクエリ、ロック待ち。
- 関連講義：L05 データベース｜遅延・ロック・接続エラー、L26 データベース性能分析｜実行計画・索引・ロック

```
SHOW FULL PROCESSLIST;
```

## I IoT・データ分析

メッセージの確認、データ品質の確認。（講義：L49 L50 L51 L52）

### MQTTメッセージを数件だけ確認 [読取]

- 環境：MQTT
- 見るところ：暗号化接続で、少数だけ確認。個人情報が流れていないか。
- 関連講義：L51 IoT｜センサー・通信・更新とセキュリティ、L52 総合ケース｜IoTデータ基盤の運用設計

```
mosquitto_sub -h ブローカー -p 8883 --cafile ca.crt -t "factory/#" -C 5 -v
```

### CSVの品質確認 [読取]

- 環境：Python
- 見るところ：欠けた値、件数、外れ値の目安。
- 関連講義：L49 データ分析｜整形・集計・可視化と誤解の防止、L50 機械学習の基礎｜学習・評価・過学習

```
python -c "import pandas as pd; df=pd.read_csv('data.csv'); print(df.shape); print(df.isna().sum()); print(df.describe())"
```

## J 変更を伴うコマンド

実行前に、承認・対象の確認・切り戻しを必ず決める。（講義：L10 L57 L59 L60）

### アカウントの無効化（Active Directory） [変更]

- 環境：PowerShell
- 見るところ：削除ではなく無効化。実行前に、対象、承認者、戻す手順を記録。
- 関連講義：L10 変更管理｜安全な本番作業と切り戻し、L57 不正アクセスとランサムウェア｜封じ込めと復旧の現実、L60 人と組織｜報告・記録・説明・再発防止

```
Disable-ADAccount -Identity 対象ユーザー
```

### サインインセッションの取り消し（Entra） [変更]

- 環境：PowerShell
- 見るところ：盗まれたセッションの無効化。パスワード変更とセットで検討。
- 関連講義：L45 Entra ID｜条件付きアクセス・多要素認証・ゲスト、L59 次善策と二次被害｜完全には止められないときに何をするか

```
Revoke-MgUserSignInSession -UserId 対象ユーザー
```

### 端末をネットワークから切り離す（Windows） [変更]

- 環境：PowerShell
- 見るところ：遠隔で実行すると、自分も接続できなくなる。電源は落とさない。
- 関連講義：L53 初動｜個人情報の流出が分かった最初の一時間、L57 不正アクセスとランサムウェア｜封じ込めと復旧の現実

```
Disable-NetAdapter -Name "Ethernet" -Confirm:$false
```

### サービスの停止 [変更]

- 環境：PowerShell
- 見るところ：停止前に、状態と依存関係を記録。再開の手順も決める。
- 関連講義：L10 変更管理｜安全な本番作業と切り戻し、L57 不正アクセスとランサムウェア｜封じ込めと復旧の現実

```
Stop-Service -Name サービス名
```

### Podの削除（再作成される） [変更]

- 環境：Kubernetes
- 見るところ：原因の証拠（ログ）を先に保存してから。
- 関連講義：L34 Kubernetes｜Pod・Service・Deploymentの障害調査、L10 変更管理｜安全な本番作業と切り戻し

```
kubectl delete pod Pod名 -n 名前空間
```

証拠収集スクリプト：`scripts/collect-evidence-readonly.ps1`（読み取り専用、Windows）
