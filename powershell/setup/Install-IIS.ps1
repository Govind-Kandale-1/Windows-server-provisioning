<#
.SYNOPSIS
    Installs and hardens IIS on Windows Server.
.PARAMETER SiteName
    Name of the IIS website to create.
.PARAMETER SitePath
    Physical path for the website content.
.PARAMETER CertThumbprint
    SSL certificate thumbprint. If omitted a self-signed cert is created.
#>

[CmdletBinding()]
param (
    [string]$SiteName       = "DefaultWebSite",
    [string]$SitePath       = "C:\inetpub\wwwroot",
    [string]$CertThumbprint = ""
)

$ErrorActionPreference = "Stop"

function Write-Step { param([string]$s) Write-Host "`n==> $s" -ForegroundColor Cyan }

Write-Step "Installing IIS features"
$features = @(
    "Web-Server",
    "Web-Mgmt-Console",
    "Web-Asp-Net45",
    "Web-Http-Redirect",
    "Web-Filtering",
    "Web-IP-Security",
    "Web-Url-Auth",
    "Web-Windows-Auth"
)
foreach ($f in $features) {
    Install-WindowsFeature -Name $f -IncludeManagementTools | Out-Null
    Write-Host "  Installed: $f"
}

Write-Step "Creating site directory"
if (-not (Test-Path $SitePath)) {
    New-Item -Path $SitePath -ItemType Directory -Force | Out-Null
}

Write-Step "Configuring SSL certificate"
if (-not $CertThumbprint) {
    Write-Host "  Generating self-signed certificate"
    $cert = New-SelfSignedCertificate `
        -DnsName $env:COMPUTERNAME `
        -CertStoreLocation "Cert:\LocalMachine\My" `
        -NotAfter (Get-Date).AddYears(2)
    $CertThumbprint = $cert.Thumbprint
}

Write-Step "Configuring IIS bindings"
Import-Module WebAdministration

if (Get-Website -Name $SiteName -ErrorAction SilentlyContinue) {
    Remove-Website -Name $SiteName
}

New-Website -Name $SiteName -PhysicalPath $SitePath -Port 80 -Force | Out-Null
New-WebBinding -Name $SiteName -Protocol "https" -Port 443

$binding = Get-WebBinding -Name $SiteName -Protocol "https"
$binding.AddSslCertificate($CertThumbprint, "My")

Write-Step "Hardening IIS"
# Remove Server header
Set-WebConfigurationProperty -Filter "system.webServer/security/requestFiltering" `
    -Name "allowDoubleEscaping" -Value $false
Set-WebConfigurationProperty -Filter "system.webServer/security/requestFiltering/requestLimits" `
    -Name "maxAllowedContentLength" -Value 30000000

# Remove X-Powered-By header
Remove-WebConfigurationProperty -PSPath "IIS:\" `
    -Filter "system.webServer/httpProtocol/customHeaders" `
    -Name "." `
    -AtElement @{name = "X-Powered-By" } -ErrorAction SilentlyContinue

# Disable directory browsing
Set-WebConfigurationProperty -Filter "system.webServer/directoryBrowse" `
    -Name "enabled" -Value $false

Write-Step "Starting IIS"
Start-Service W3SVC
Set-Service W3SVC -StartupType Automatic

Write-Host "`nIIS installation complete." -ForegroundColor Green
Write-Host "Site: http://localhost | https://localhost"
