# AI-HUB read-only evidence collection (Windows PowerShell 5.1)
# Purpose: first-hour evidence snapshot. It only READS system state and WRITES files into a new output folder.
# It does not change settings, delete anything, stop services, or send data anywhere.
# Run as Administrator for the Security log. Output may contain personal data: keep it in a restricted folder.
[CmdletBinding()]
param(
  [string]$OutputRoot = (Join-Path $env:USERPROFILE "evidence"),
  [int]$Hours = 24
)
$ErrorActionPreference = "Continue"
$stamp = (Get-Date).ToUniversalTime().ToString("yyyyMMdd-HHmmss") + "Z"
$out = Join-Path $OutputRoot ("{0}-{1}" -f $env:COMPUTERNAME, $stamp)
New-Item -ItemType Directory -Force -Path $out | Out-Null
$log = Join-Path $out "_collection-log.txt"
function Note($m) { ("{0}  {1}" -f (Get-Date).ToUniversalTime().ToString("o"), $m) | Add-Content -LiteralPath $log -Encoding UTF8 }
function Step($name, [scriptblock]$block) {
  try { Note "START $name"; & $block; Note "OK    $name" }
  catch { Note ("FAIL  $name : " + $_.Exception.Message); Write-Warning ("$name failed: " + $_.Exception.Message) }
}
Note ("Collector started by {0} on {1}" -f $env:USERNAME, $env:COMPUTERNAME)
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
Note ("Administrator: {0}" -f $isAdmin)
$since = (Get-Date).AddHours(-$Hours)

Step "basic-info" {
  [pscustomobject]@{
    LocalTime = (Get-Date).ToString("o"); UtcTime = (Get-Date).ToUniversalTime().ToString("o")
    TimeZone = (Get-TimeZone).Id; User = $env:USERNAME; Computer = $env:COMPUTERNAME
    OS = (Get-CimInstance Win32_OperatingSystem).Caption; LastBoot = (Get-CimInstance Win32_OperatingSystem).LastBootUpTime
  } | Export-Csv -LiteralPath (Join-Path $out "basic-info.csv") -NoTypeInformation -Encoding UTF8
}
Step "local-administrators" { Get-LocalGroupMember -Group Administrators | Select-Object Name,ObjectClass,PrincipalSource | Export-Csv -LiteralPath (Join-Path $out "local-administrators.csv") -NoTypeInformation -Encoding UTF8 }
Step "processes" { Get-CimInstance Win32_Process | Select-Object ProcessId,ParentProcessId,Name,ExecutablePath,CreationDate | Export-Csv -LiteralPath (Join-Path $out "processes.csv") -NoTypeInformation -Encoding UTF8 }
Step "tcp-connections" { Get-NetTCPConnection | Select-Object State,LocalAddress,LocalPort,RemoteAddress,RemotePort,OwningProcess | Export-Csv -LiteralPath (Join-Path $out "tcp-connections.csv") -NoTypeInformation -Encoding UTF8 }
Step "services" { Get-CimInstance Win32_Service | Select-Object Name,State,StartMode,PathName,StartName | Export-Csv -LiteralPath (Join-Path $out "services.csv") -NoTypeInformation -Encoding UTF8 }
Step "scheduled-tasks" { Get-ScheduledTask | Select-Object TaskPath,TaskName,State,@{n="Run";e={($_.Actions | ForEach-Object { $_.Execute + " " + $_.Arguments }) -join " | "}} | Export-Csv -LiteralPath (Join-Path $out "scheduled-tasks.csv") -NoTypeInformation -Encoding UTF8 }
Step "run-keys" { Get-ItemProperty "HKLM:\Software\Microsoft\Windows\CurrentVersion\Run","HKCU:\Software\Microsoft\Windows\CurrentVersion\Run" -ErrorAction SilentlyContinue | Out-File -LiteralPath (Join-Path $out "run-keys.txt") -Encoding UTF8 }
Step "defender" {
  Get-MpThreatDetection | Select-Object InitialDetectionTime,ThreatID,Resources | Export-Csv -LiteralPath (Join-Path $out "defender-detections.csv") -NoTypeInformation -Encoding UTF8
  Get-MpComputerStatus | Select-Object AMRunningMode,AntivirusEnabled,AntivirusSignatureLastUpdated | Export-Csv -LiteralPath (Join-Path $out "defender-status.csv") -NoTypeInformation -Encoding UTF8
}
Step "event-security-summary" {
  $ids = 4624,4625,4648,4720,4722,4724,4728,4732,4738,1102
  Get-WinEvent -FilterHashtable @{LogName="Security";Id=$ids;StartTime=$since} -ErrorAction Stop |
    Select-Object TimeCreated,Id,ProviderName,@{n="Message1";e={($_.Message -split "`r?`n")[0]}} |
    Export-Csv -LiteralPath (Join-Path $out "events-security.csv") -NoTypeInformation -Encoding UTF8
}
Step "event-system-summary" {
  Get-WinEvent -FilterHashtable @{LogName="System";Id=104,7045,7036;StartTime=$since} -ErrorAction Stop |
    Select-Object TimeCreated,Id,ProviderName,@{n="Message1";e={($_.Message -split "`r?`n")[0]}} |
    Export-Csv -LiteralPath (Join-Path $out "events-system.csv") -NoTypeInformation -Encoding UTF8
}
Step "shadow-copies" { (vssadmin list shadows 2>&1) | Out-File -LiteralPath (Join-Path $out "shadow-copies.txt") -Encoding UTF8 }
Step "hash-manifest" {
  Get-ChildItem -LiteralPath $out -File | Where-Object { $_.Name -ne "SHA256-manifest.csv" } |
    Get-FileHash -Algorithm SHA256 | Select-Object Hash,@{n="File";e={Split-Path $_.Path -Leaf}} |
    Export-Csv -LiteralPath (Join-Path $out "SHA256-manifest.csv") -NoTypeInformation -Encoding UTF8
}
Note "Collector finished"
Write-Host ("Evidence folder: " + $out)
Write-Host "Keep this folder read-only and restricted. Record who collected it and when."
