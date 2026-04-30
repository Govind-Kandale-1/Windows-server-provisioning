<#
.SYNOPSIS
    Applies a security-hardened Windows Firewall baseline.
    Blocks all inbound by default, then opens only the specified ports.
#>

[CmdletBinding()]
param (
    [string[]]$AllowedRDPSources = @("10.0.0.0/8"),
    [switch]$EnableIIS,
    [switch]$EnableWinRM
)

$ErrorActionPreference = "Stop"
function Write-Step { param([string]$s) Write-Host "`n==> $s" -ForegroundColor Cyan }

Write-Step "Setting firewall profiles to block inbound by default"
Set-NetFirewallProfile -Profile Domain,Public,Private -DefaultInboundAction Block -DefaultOutboundAction Allow

Write-Step "Removing all existing custom inbound rules"
Get-NetFirewallRule -Direction Inbound -ErrorAction SilentlyContinue |
    Where-Object { $_.Group -notmatch "Core Networking" } |
    Remove-NetFirewallRule -ErrorAction SilentlyContinue

Write-Step "Adding RDP rule (restricted sources)"
New-NetFirewallRule `
    -Name "Allow-RDP-Restricted" `
    -DisplayName "RDP (Restricted)" `
    -Protocol TCP `
    -LocalPort 3389 `
    -RemoteAddress $AllowedRDPSources `
    -Action Allow `
    -Direction Inbound `
    -Profile Any | Out-Null

if ($EnableWinRM) {
    Write-Step "Adding WinRM rules"
    New-NetFirewallRule `
        -Name "Allow-WinRM-HTTP" `
        -DisplayName "WinRM HTTP" `
        -Protocol TCP `
        -LocalPort 5985 `
        -RemoteAddress $AllowedRDPSources `
        -Action Allow `
        -Direction Inbound | Out-Null

    New-NetFirewallRule `
        -Name "Allow-WinRM-HTTPS" `
        -DisplayName "WinRM HTTPS" `
        -Protocol TCP `
        -LocalPort 5986 `
        -RemoteAddress $AllowedRDPSources `
        -Action Allow `
        -Direction Inbound | Out-Null
}

if ($EnableIIS) {
    Write-Step "Adding HTTP/HTTPS rules for IIS"
    New-NetFirewallRule `
        -Name "Allow-HTTP" `
        -DisplayName "HTTP (80)" `
        -Protocol TCP -LocalPort 80 `
        -Action Allow -Direction Inbound | Out-Null

    New-NetFirewallRule `
        -Name "Allow-HTTPS" `
        -DisplayName "HTTPS (443)" `
        -Protocol TCP -LocalPort 443 `
        -Action Allow -Direction Inbound | Out-Null
}

Write-Step "Blocking legacy protocols"
New-NetFirewallRule -Name "Block-SMBv1" -DisplayName "Block SMBv1" `
    -Protocol TCP -LocalPort 445 -Action Block -Direction Inbound | Out-Null

New-NetFirewallRule -Name "Block-Telnet" -DisplayName "Block Telnet" `
    -Protocol TCP -LocalPort 23 -Action Block -Direction Inbound | Out-Null

New-NetFirewallRule -Name "Block-FTP" -DisplayName "Block FTP" `
    -Protocol TCP -LocalPort 21 -Action Block -Direction Inbound | Out-Null

Write-Host "`nFirewall configuration complete." -ForegroundColor Green
Get-NetFirewallRule -Direction Inbound | Where-Object Enabled -eq True |
    Select-Object Name, DisplayName, Action | Format-Table -AutoSize
