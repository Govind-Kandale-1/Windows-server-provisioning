<#
.SYNOPSIS
    Applies CIS-aligned security hardening baseline to Windows Server.
#>

[CmdletBinding()]
param()

$ErrorActionPreference = "Stop"
function Write-Step { param([string]$s) Write-Host "`n==> $s" -ForegroundColor Cyan }
function Set-Reg {
    param([string]$Path, [string]$Name, $Value, [string]$Type = "DWord")
    if (-not (Test-Path $Path)) { New-Item -Path $Path -Force | Out-Null }
    Set-ItemProperty -Path $Path -Name $Name -Value $Value -Type $Type
}

Write-Step "Disabling SMBv1"
Set-SmbServerConfiguration -EnableSMB1Protocol $false -Force
Set-Reg "HKLM:\SYSTEM\CurrentControlSet\Services\LanmanServer\Parameters" "SMB1" 0

Write-Step "Disabling LLMNR"
Set-Reg "HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\DNSClient" "EnableMulticast" 0

Write-Step "Disabling NetBIOS over TCP/IP"
$adapters = Get-WmiObject Win32_NetworkAdapterConfiguration -Filter "IPEnabled=True"
foreach ($a in $adapters) { $a.SetTcpipNetbios(2) | Out-Null }

Write-Step "Configuring password policy"
net accounts /minpwlen:14 /maxpwage:90 /minpwage:1 /uniquepw:24 | Out-Null

Write-Step "Configuring account lockout policy"
net accounts /lockoutthreshold:5 /lockoutduration:30 /lockoutwindow:30 | Out-Null

Write-Step "Enabling audit policies"
$auditCategories = @(
    "Account Logon",
    "Account Management",
    "Logon/Logoff",
    "Object Access",
    "Policy Change",
    "Privilege Use",
    "System"
)
foreach ($cat in $auditCategories) {
    auditpol /set /category:"$cat" /success:enable /failure:enable | Out-Null
}

Write-Step "Disabling unnecessary services"
$services = @("Fax", "XblAuthManager", "XblGameSave", "RemoteRegistry", "Spooler")
foreach ($svc in $services) {
    if (Get-Service $svc -ErrorAction SilentlyContinue) {
        Stop-Service $svc -Force -ErrorAction SilentlyContinue
        Set-Service $svc -StartupType Disabled -ErrorAction SilentlyContinue
        Write-Host "  Disabled: $svc"
    }
}

Write-Step "Configuring TLS — disabling TLS 1.0 and 1.1"
$tlsPaths = @(
    "HKLM:\SYSTEM\CurrentControlSet\Control\SecurityProviders\SCHANNEL\Protocols\TLS 1.0\Server",
    "HKLM:\SYSTEM\CurrentControlSet\Control\SecurityProviders\SCHANNEL\Protocols\TLS 1.0\Client",
    "HKLM:\SYSTEM\CurrentControlSet\Control\SecurityProviders\SCHANNEL\Protocols\TLS 1.1\Server",
    "HKLM:\SYSTEM\CurrentControlSet\Control\SecurityProviders\SCHANNEL\Protocols\TLS 1.1\Client"
)
foreach ($path in $tlsPaths) {
    Set-Reg $path "Enabled" 0
    Set-Reg $path "DisabledByDefault" 1
}

Write-Step "Enabling TLS 1.2"
$tls12Paths = @(
    "HKLM:\SYSTEM\CurrentControlSet\Control\SecurityProviders\SCHANNEL\Protocols\TLS 1.2\Server",
    "HKLM:\SYSTEM\CurrentControlSet\Control\SecurityProviders\SCHANNEL\Protocols\TLS 1.2\Client"
)
foreach ($path in $tls12Paths) {
    Set-Reg $path "Enabled" 1
    Set-Reg $path "DisabledByDefault" 0
}

Write-Step "Enabling Windows Defender"
Set-MpPreference -DisableRealtimeMonitoring $false
Set-MpPreference -MAPSReporting Advanced
Set-MpPreference -SubmitSamplesConsent SendAllSamples

Write-Host "`nSecurity baseline applied successfully." -ForegroundColor Green
