<powershell>
# Bootstrap script — runs once on first boot via EC2 user data

$ErrorActionPreference = "Stop"
$LogFile = "C:\bootstrap.log"

function Write-Log {
    param([string]$Message)
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    "$timestamp  $Message" | Tee-Object -FilePath $LogFile -Append
}

Write-Log "=== Bootstrap started ==="

# Set hostname
$hostname = "${hostname}"
if ($env:COMPUTERNAME -ne $hostname) {
    Write-Log "Setting hostname to $hostname"
    Rename-Computer -NewName $hostname -Force
}

# Set admin password
$adminPassword = ConvertTo-SecureString "${admin_password}" -AsPlainText -Force
$adminUser = [adsi]"WinNT://./Administrator,user"
$adminUser.SetPassword("${admin_password}")
Write-Log "Administrator password set"

# Enable WinRM for Ansible
Write-Log "Configuring WinRM"
winrm quickconfig -quiet
winrm set winrm/config/service '@{AllowUnencrypted="false"}'
winrm set winrm/config/service/auth '@{Basic="true"}'
winrm set winrm/config/winrs '@{MaxMemoryPerShellMB="1024"}'
Set-Item -Path WSMan:\localhost\Service\Auth\Certificate -Value $true

# Enable HTTPS WinRM
$cert = New-SelfSignedCertificate -DnsName $env:COMPUTERNAME -CertStoreLocation Cert:\LocalMachine\My
New-Item -Path WSMan:\localhost\Listener -Transport HTTPS -Address * -CertificateThumbPrint $cert.Thumbprint -Force
New-NetFirewallRule -Name "WinRM-HTTPS" -DisplayName "WinRM HTTPS" -Protocol TCP -LocalPort 5986 -Action Allow
Write-Log "WinRM HTTPS configured"

# Install AWS CloudWatch Agent
Write-Log "Installing CloudWatch Agent"
$cwAgentUrl = "https://s3.amazonaws.com/amazoncloudwatch-agent/windows/amd64/latest/amazon-cloudwatch-agent.msi"
$cwAgentPath = "C:\cloudwatch-agent.msi"
Invoke-WebRequest -Uri $cwAgentUrl -OutFile $cwAgentPath -UseBasicParsing
Start-Process msiexec.exe -ArgumentList "/i $cwAgentPath /qn" -Wait

# Install Chocolatey
Write-Log "Installing Chocolatey"
Set-ExecutionPolicy Bypass -Scope Process -Force
[System.Net.ServicePointManager]::SecurityProtocol = [System.Net.ServicePointManager]::SecurityProtocol -bor 3072
Invoke-Expression ((New-Object System.Net.WebClient).DownloadString('https://community.chocolatey.org/install.ps1'))

# Install common tools
Write-Log "Installing common tools"
choco install -y notepadplusplus 7zip git

# Set environment tag
[System.Environment]::SetEnvironmentVariable("ENVIRONMENT", "${environment}", "Machine")

# Enable Windows Updates via SSM — let SSM Patch Manager handle updates
Write-Log "Configuring SSM agent"
Restart-Service AmazonSSMAgent -Force

Write-Log "=== Bootstrap complete. Rebooting... ==="
Restart-Computer -Force
</powershell>
