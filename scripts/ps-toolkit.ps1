# AI-HUB PowerShell toolkit: read-only investigation helpers.
# Load into the current session (dot-source):   . .\scripts\ps-toolkit.ps1
# List the functions:                           Hub-Help
# Compatible with Windows PowerShell 5.1. Nothing here changes system settings.
# Output can contain personal information. Save results only to restricted folders.

function Hub-Help {
  <#
  .SYNOPSIS
  List the Hub-* functions and what they do.
  #>
  $rows = @(
    @('Hub-Now',          'Record UTC time, user and host (start of every record)'),
    @('Hub-FailedLogons', 'Failed Windows logons (4625) grouped by source and user'),
    @('Hub-SuccessLogons','Successful logons (4624), filter by logon type'),
    @('Hub-LogCleared',   'Event log cleared records (1102 / 104)'),
    @('Hub-NewServices',  'Services installed recently (7045)'),
    @('Hub-Persistence',  'Scheduled tasks (non-Microsoft) and Run keys'),
    @('Hub-Connections',  'TCP connections with owning process'),
    @('Hub-ProcessTree',  'Processes with parent process and command line'),
    @('Hub-LocalAdmins',  'Members of the local Administrators group'),
    @('Hub-PortCheck',    'Test whether a TCP port can be reached'),
    @('Hub-CertExpiry',   'Show a server certificate expiry, issuer and name'),
    @('Hub-DnsCheck',     'Resolve a name, optionally against a chosen DNS server'),
    @('Hub-RecentFiles',  'Files changed in the last N hours'),
    @('Hub-FileHash',     'SHA256 hash of a file'),
    @('Hub-DiskUsage',    'Largest sub-folders under a path'),
    @('Hub-Shares',       'SMB shares exposed by this PC'),
    @('Hub-Firewall',     'Enabled inbound Allow firewall rules'),
    @('Hub-Startup',      'Startup commands registered with Windows'),
    @('Hub-Hotfix',       'Recently installed Windows updates'),
    @('Hub-Record',       'Run a command and save time, user, command, output and hash')
  )
  foreach ($r in $rows) { '{0,-18} {1}' -f $r[0], $r[1] }
}

function Hub-Now {
  <#
  .SYNOPSIS
  Show current UTC time, local time, user and host.
  #>
  [pscustomobject]@{
    UtcTime   = (Get-Date).ToUniversalTime().ToString('o')
    LocalTime = (Get-Date).ToString('o')
    User      = [Environment]::UserName
    Host      = [Environment]::MachineName
  }
}

function Hub-FailedLogons {
  <#
  .SYNOPSIS
  Failed logons (event 4625) in the last N hours, grouped by source address and user. Needs administrator rights.
  .EXAMPLE
  Hub-FailedLogons -Hours 24 -Top 20
  #>
  [CmdletBinding()]
  param(
    [ValidateRange(1,720)][int]$Hours = 24,
    [ValidateRange(1,500)][int]$Top = 20,
    [string]$ComputerName = $env:COMPUTERNAME
  )
  $start = (Get-Date).AddHours(-$Hours)
  try {
    $ev = Get-WinEvent -ComputerName $ComputerName -FilterHashtable @{ LogName = 'Security'; Id = 4625; StartTime = $start } -ErrorAction Stop
  } catch {
    if ($_.FullyQualifiedErrorId -like 'NoMatchingEventsFound*' -or $_.Exception.Message -match 'No events were found') { Write-Host 'No failed logons in the period.'; return }
    Write-Error ('Cannot read the Security log (administrator rights needed): ' + $_.Exception.Message); return
  }
  $ev | ForEach-Object {
    $p = $_.Properties
    [pscustomobject]@{ User = [string]$p[5].Value; Source = [string]$p[19].Value; LogonType = [string]$p[10].Value }
  } | Group-Object Source, User | Sort-Object Count -Descending | Select-Object -First $Top |
    ForEach-Object { [pscustomobject]@{ Count = $_.Count; Source = $_.Group[0].Source; User = $_.Group[0].User; LogonType = $_.Group[0].LogonType } }
}

function Hub-SuccessLogons {
  <#
  .SYNOPSIS
  Successful logons (event 4624). Default shows remote types 3 (network) and 10 (remote desktop).
  .EXAMPLE
  Hub-SuccessLogons -Hours 48 -LogonType 10
  #>
  [CmdletBinding()]
  param(
    [ValidateRange(1,720)][int]$Hours = 24,
    [int[]]$LogonType = @(3,10),
    [ValidateRange(1,1000)][int]$Top = 50
  )
  $start = (Get-Date).AddHours(-$Hours)
  try {
    $ev = Get-WinEvent -FilterHashtable @{ LogName = 'Security'; Id = 4624; StartTime = $start } -ErrorAction Stop
  } catch {
    if ($_.FullyQualifiedErrorId -like 'NoMatchingEventsFound*' -or $_.Exception.Message -match 'No events were found') { Write-Host 'No logons in the period.'; return }
    Write-Error ('Cannot read the Security log (administrator rights needed): ' + $_.Exception.Message); return
  }
  $ev | ForEach-Object {
    $p = $_.Properties
    [pscustomobject]@{ Time = $_.TimeCreated; User = [string]$p[5].Value; LogonType = [int]$p[8].Value; Source = [string]$p[18].Value }
  } | Where-Object { $LogonType -contains $_.LogonType } | Select-Object -First $Top
}

function Hub-LogCleared {
  <#
  .SYNOPSIS
  Records that an event log was cleared (Security 1102, System 104). A serious sign if unexpected.
  #>
  [CmdletBinding()]
  param([ValidateRange(1,3650)][int]$Days = 30)
  $start = (Get-Date).AddDays(-$Days)
  $out = @()
  foreach ($q in @(@{ LogName = 'Security'; Id = 1102 }, @{ LogName = 'System'; Id = 104 })) {
    $q['StartTime'] = $start
    try { $out += Get-WinEvent -FilterHashtable $q -ErrorAction Stop } catch { }
  }
  if (@($out).Count -eq 0) { Write-Host 'No log-cleared records in the period.'; return }
  $out | Select-Object TimeCreated, Id, LogName, ProviderName | Sort-Object TimeCreated
}

function Hub-NewServices {
  <#
  .SYNOPSIS
  Services installed in the last N days (System event 7045). Attackers often install services to persist.
  #>
  [CmdletBinding()]
  param([ValidateRange(1,3650)][int]$Days = 7)
  $start = (Get-Date).AddDays(-$Days)
  try {
    $ev = Get-WinEvent -FilterHashtable @{ LogName = 'System'; Id = 7045; StartTime = $start } -ErrorAction Stop
  } catch {
    if ($_.FullyQualifiedErrorId -like 'NoMatchingEventsFound*' -or $_.Exception.Message -match 'No events were found') { Write-Host 'No new services in the period.'; return }
    Write-Error $_.Exception.Message; return
  }
  $ev | ForEach-Object {
    [pscustomobject]@{ Time = $_.TimeCreated; ServiceName = [string]$_.Properties[0].Value; ImagePath = [string]$_.Properties[1].Value; Account = [string]$_.Properties[4].Value }
  }
}

function Hub-Persistence {
  <#
  .SYNOPSIS
  Places where software starts itself: non-Microsoft scheduled tasks and Run registry keys.
  #>
  [CmdletBinding()]
  param()
  Write-Host '--- Scheduled tasks (not under \Microsoft\)'
  try {
    Get-ScheduledTask -ErrorAction Stop | Where-Object { $_.TaskPath -notlike '\Microsoft\*' } |
      Select-Object TaskPath, TaskName, State, @{ n = 'Action'; e = { ($_.Actions | ForEach-Object { $_.Execute + ' ' + $_.Arguments }) -join ' ; ' } }
  } catch { Write-Warning 'Get-ScheduledTask is not available here.' }
  Write-Host '--- Run keys'
  foreach ($k in @('HKLM:\Software\Microsoft\Windows\CurrentVersion\Run', 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run')) {
    if (Test-Path $k) { Write-Host $k; Get-ItemProperty $k | Select-Object * -ExcludeProperty PS* }
  }
}

function Hub-Connections {
  <#
  .SYNOPSIS
  TCP connections with the owning process name. Use -All to include listening and other states.
  #>
  [CmdletBinding()]
  param([switch]$All)
  $c = Get-NetTCPConnection -ErrorAction Stop
  if (-not $All) { $c = $c | Where-Object { $_.State -eq 'Established' } }
  $c | ForEach-Object {
    $pn = ''
    try { $pn = (Get-Process -Id $_.OwningProcess -ErrorAction Stop).ProcessName } catch { }
    [pscustomobject]@{ Local = ($_.LocalAddress + ':' + $_.LocalPort); Remote = ($_.RemoteAddress + ':' + $_.RemotePort); State = $_.State; Pid = $_.OwningProcess; Process = $pn }
  } | Sort-Object Process, Remote
}

function Hub-ProcessTree {
  <#
  .SYNOPSIS
  Processes with parent process id, parent name and command line.
  #>
  [CmdletBinding()]
  param([string]$Name = '*')
  $all = Get-CimInstance Win32_Process -ErrorAction Stop
  $byId = @{}
  foreach ($p in $all) { $byId[[int]$p.ProcessId] = $p.Name }
  $all | Where-Object { $_.Name -like $Name } | ForEach-Object {
    $pp = ''
    if ($byId.ContainsKey([int]$_.ParentProcessId)) { $pp = $byId[[int]$_.ParentProcessId] }
    [pscustomobject]@{ Pid = $_.ProcessId; Name = $_.Name; ParentPid = $_.ParentProcessId; Parent = $pp; CommandLine = $_.CommandLine }
  } | Sort-Object ParentPid, Pid
}

function Hub-LocalAdmins {
  <#
  .SYNOPSIS
  Members of the local Administrators group.
  #>
  [CmdletBinding()]
  param()
  Get-LocalGroupMember -Group 'Administrators' -ErrorAction Stop | Select-Object Name, ObjectClass, PrincipalSource
}

function Hub-PortCheck {
  <#
  .SYNOPSIS
  Test whether a TCP port is reachable. Works without extra modules.
  .EXAMPLE
  Hub-PortCheck -HostName example.com -Port 443
  #>
  [CmdletBinding()]
  param(
    [Parameter(Mandatory = $true)][ValidatePattern('^[A-Za-z0-9._:-]+$')][string]$HostName,
    [Parameter(Mandatory = $true)][ValidateRange(1,65535)][int]$Port,
    [ValidateRange(200,30000)][int]$TimeoutMs = 3000
  )
  $sw = [Diagnostics.Stopwatch]::StartNew()
  $client = New-Object System.Net.Sockets.TcpClient
  $ok = $false; $err = ''
  try {
    $iar = $client.BeginConnect($HostName, $Port, $null, $null)
    if ($iar.AsyncWaitHandle.WaitOne($TimeoutMs, $false)) { $client.EndConnect($iar); $ok = $client.Connected } else { $err = 'timeout' }
  } catch { $err = $_.Exception.Message }
  finally { $client.Close() }
  $sw.Stop()
  [pscustomobject]@{ Host = $HostName; Port = $Port; Reachable = $ok; Milliseconds = $sw.ElapsedMilliseconds; Error = $err }
}

function Hub-CertExpiry {
  <#
  .SYNOPSIS
  Show a server certificate: subject, issuer, expiry and days left.
  .EXAMPLE
  Hub-CertExpiry -HostName example.com
  #>
  [CmdletBinding()]
  param(
    [Parameter(Mandatory = $true)][ValidatePattern('^[A-Za-z0-9._-]+$')][string]$HostName,
    [ValidateRange(1,65535)][int]$Port = 443
  )
  $client = New-Object System.Net.Sockets.TcpClient
  try {
    $client.Connect($HostName, $Port)
    $cb = [Net.Security.RemoteCertificateValidationCallback]{ param($s, $c, $ch, $e) $true }
    $ssl = New-Object System.Net.Security.SslStream($client.GetStream(), $false, $cb)
    $ssl.AuthenticateAsClient($HostName)
    $cert = New-Object System.Security.Cryptography.X509Certificates.X509Certificate2($ssl.RemoteCertificate)
    [pscustomobject]@{
      Subject  = $cert.Subject
      Issuer   = $cert.Issuer
      NotAfter = $cert.NotAfter
      DaysLeft = [int]($cert.NotAfter - (Get-Date)).TotalDays
      DnsNames = (($cert.Extensions | Where-Object { $_.Oid.Value -eq '2.5.29.17' } | ForEach-Object { $_.Format($false) }) -join '')
    }
  } catch { Write-Error ('Cannot read the certificate: ' + $_.Exception.Message) }
  finally { $client.Close() }
}

function Hub-DnsCheck {
  <#
  .SYNOPSIS
  Resolve a name. Compare internal and external DNS with -Server.
  .EXAMPLE
  Hub-DnsCheck -Name example.com -Server 8.8.8.8
  #>
  [CmdletBinding()]
  param(
    [Parameter(Mandatory = $true)][ValidatePattern('^[A-Za-z0-9._-]+$')][string]$Name,
    [string]$Server
  )
  if (-not (Get-Command Resolve-DnsName -ErrorAction SilentlyContinue)) {
    Write-Warning 'Resolve-DnsName is not available. Falling back to .NET resolver.'
    [Net.Dns]::GetHostAddresses($Name) | ForEach-Object { [pscustomobject]@{ Name = $Name; Address = $_.IPAddressToString } }
    return
  }
  if ($Server) { Resolve-DnsName -Name $Name -Server $Server -ErrorAction Stop } else { Resolve-DnsName -Name $Name -ErrorAction Stop }
}

function Hub-RecentFiles {
  <#
  .SYNOPSIS
  Files changed in the last N hours under a path. Searching a whole drive is slow; avoid production hours.
  .EXAMPLE
  Hub-RecentFiles -Path C:\Users\Public -Hours 24 -Top 50
  #>
  [CmdletBinding()]
  param(
    [Parameter(Mandatory = $true)][string]$Path,
    [ValidateRange(1,8760)][int]$Hours = 24,
    [ValidateRange(1,5000)][int]$Top = 100
  )
  if (-not (Test-Path -LiteralPath $Path)) { Write-Error ('Path not found: ' + $Path); return }
  $since = (Get-Date).AddHours(-$Hours)
  Get-ChildItem -LiteralPath $Path -Recurse -File -Force -ErrorAction SilentlyContinue |
    Where-Object { $_.LastWriteTime -ge $since } |
    Sort-Object LastWriteTime -Descending | Select-Object -First $Top FullName, Length, LastWriteTime
}

function Hub-FileHash {
  <#
  .SYNOPSIS
  SHA256 hash of one or more files. Keep the hash with your records.
  #>
  [CmdletBinding()]
  param([Parameter(Mandatory = $true, ValueFromPipeline = $true)][string[]]$Path)
  process {
    foreach ($p in $Path) {
      if (-not (Test-Path -LiteralPath $p -PathType Leaf)) { Write-Error ('File not found: ' + $p); continue }
      $sha = [Security.Cryptography.SHA256]::Create()
      $fs = [IO.File]::OpenRead((Resolve-Path -LiteralPath $p).Path)
      try { $h = [BitConverter]::ToString($sha.ComputeHash($fs)).Replace('-', '') } finally { $fs.Close() }
      [pscustomobject]@{ Sha256 = $h; Path = $p }
    }
  }
}

function Hub-DiskUsage {
  <#
  .SYNOPSIS
  Largest immediate sub-folders under a path, in MB.
  #>
  [CmdletBinding()]
  param(
    [Parameter(Mandatory = $true)][string]$Path,
    [ValidateRange(1,200)][int]$Top = 15
  )
  if (-not (Test-Path -LiteralPath $Path)) { Write-Error ('Path not found: ' + $Path); return }
  Get-ChildItem -LiteralPath $Path -Directory -Force -ErrorAction SilentlyContinue | ForEach-Object {
    $sum = (Get-ChildItem -LiteralPath $_.FullName -Recurse -File -Force -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum
    if ($null -eq $sum) { $sum = 0 }
    [pscustomobject]@{ MB = [math]::Round($sum / 1MB, 1); Folder = $_.FullName }
  } | Sort-Object MB -Descending | Select-Object -First $Top
}

function Hub-Shares {
  <#
  .SYNOPSIS
  SMB shares exposed by this PC (read-only).
  #>
  [CmdletBinding()]
  param()
  Get-SmbShare -ErrorAction Stop | Select-Object Name, Path, Description, ScopeName
}

function Hub-Firewall {
  <#
  .SYNOPSIS
  Enabled inbound Allow rules, with profile (read-only).
  #>
  [CmdletBinding()]
  param([ValidateRange(1,1000)][int]$Top = 50)
  Get-NetFirewallRule -Direction Inbound -Action Allow -Enabled True -ErrorAction Stop |
    Select-Object -First $Top DisplayName, Profile, Group
}

function Hub-Startup {
  <#
  .SYNOPSIS
  Startup commands registered with Windows (read-only).
  #>
  [CmdletBinding()]
  param()
  Get-CimInstance -ClassName Win32_StartupCommand -ErrorAction Stop | Select-Object Name, Command, Location, User
}

function Hub-Hotfix {
  <#
  .SYNOPSIS
  Recently installed Windows updates (read-only).
  #>
  [CmdletBinding()]
  param([ValidateRange(1,500)][int]$Top = 20)
  Get-HotFix -ErrorAction Stop | Sort-Object InstalledOn -Descending | Select-Object -First $Top HotFixID, Description, InstalledOn, InstalledBy
}

function Hub-Record {
  <#
  .SYNOPSIS
  Run a script block, show the output, and save a record (time, user, host, command text, output) with a SHA256 hash.
  Default folder: Documents\hub-records (restrict its permissions: it may contain personal information).
  .EXAMPLE
  Hub-Record -Name failed-logons -Command { Hub-FailedLogons -Hours 24 }
  #>
  [CmdletBinding()]
  param(
    [Parameter(Mandatory = $true)][ValidatePattern('^[A-Za-z0-9_-]+$')][string]$Name,
    [Parameter(Mandatory = $true)][scriptblock]$Command,
    [string]$OutDir = (Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'hub-records')
  )
  if (-not (Test-Path -LiteralPath $OutDir)) { New-Item -ItemType Directory -Path $OutDir | Out-Null }
  $stamp = (Get-Date).ToUniversalTime().ToString('yyyyMMddTHHmmssZ')
  $file = Join-Path $OutDir ($stamp + '-' + $Name + '.txt')
  $body = (& $Command 2>&1 | Out-String -Width 220)
  $head = @(
    'time_utc : ' + (Get-Date).ToUniversalTime().ToString('o'),
    'user     : ' + [Environment]::UserName,
    'host     : ' + [Environment]::MachineName,
    'command  : ' + $Command.ToString().Trim(),
    '----------'
  ) -join [Environment]::NewLine
  $text = $head + [Environment]::NewLine + $body
  [IO.File]::WriteAllText($file, $text, (New-Object Text.UTF8Encoding($false)))
  $sha = [BitConverter]::ToString([Security.Cryptography.SHA256]::Create().ComputeHash([IO.File]::ReadAllBytes($file))).Replace('-', '')
  Add-Content -LiteralPath (Join-Path $OutDir 'SHA256-manifest.txt') -Value ($sha + '  ' + (Split-Path $file -Leaf))
  Write-Host $body
  Write-Host ('saved: ' + $file)
  Write-Host ('sha256: ' + $sha)
}
