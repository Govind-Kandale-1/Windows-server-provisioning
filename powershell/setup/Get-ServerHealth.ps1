<#
.SYNOPSIS
    Generates a health report for a Windows Server instance.
    Outputs JSON suitable for ingestion into CloudWatch or Grafana.
#>

[CmdletBinding()]
param (
    [switch]$OutputJson
)

$report = [ordered]@{
    Timestamp    = (Get-Date -Format "o")
    Hostname     = $env:COMPUTERNAME
    OS           = (Get-WmiObject Win32_OperatingSystem).Caption
    Uptime       = [string]((Get-Date) - (gcim Win32_OperatingSystem).LastBootUpTime)
    CPU          = @{
        LoadPercent = (Get-WmiObject Win32_Processor | Measure-Object LoadPercentage -Average).Average
    }
    Memory       = @{
        TotalGB     = [math]::Round((Get-WmiObject Win32_ComputerSystem).TotalPhysicalMemory / 1GB, 2)
        FreeGB      = [math]::Round((Get-WmiObject Win32_OperatingSystem).FreePhysicalMemory / 1MB, 2)
        UsedPercent = [math]::Round(
            (1 - (Get-WmiObject Win32_OperatingSystem).FreePhysicalMemory /
                 (Get-WmiObject Win32_OperatingSystem).TotalVisibleMemorySize) * 100, 1)
    }
    Disks        = @(
        Get-WmiObject Win32_LogicalDisk -Filter "DriveType=3" | ForEach-Object {
            @{
                Drive       = $_.DeviceID
                TotalGB     = [math]::Round($_.Size / 1GB, 2)
                FreeGB      = [math]::Round($_.FreeSpace / 1GB, 2)
                UsedPercent = [math]::Round((1 - $_.FreeSpace / $_.Size) * 100, 1)
            }
        }
    )
    Services     = @{
        SSMAgent    = (Get-Service AmazonSSMAgent -ErrorAction SilentlyContinue).Status
        WinRM       = (Get-Service WinRM -ErrorAction SilentlyContinue).Status
        Defender    = (Get-Service WinDefend -ErrorAction SilentlyContinue).Status
        W3SVC       = (Get-Service W3SVC -ErrorAction SilentlyContinue).Status
    }
    WindowsUpdate = @{
        PendingUpdates = (Get-HotFix | Sort-Object InstalledOn -Descending | Select-Object -First 1).HotFixID
    }
    Firewall     = @{
        DomainProfile  = (Get-NetFirewallProfile -Profile Domain).Enabled
        PrivateProfile = (Get-NetFirewallProfile -Profile Private).Enabled
        PublicProfile  = (Get-NetFirewallProfile -Profile Public).Enabled
    }
}

if ($OutputJson) {
    $report | ConvertTo-Json -Depth 5
} else {
    Write-Host "`n=== Server Health Report ===" -ForegroundColor Cyan
    Write-Host "Hostname  : $($report.Hostname)"
    Write-Host "OS        : $($report.OS)"
    Write-Host "Uptime    : $($report.Uptime)"
    Write-Host "CPU Load  : $($report.CPU.LoadPercent)%"
    Write-Host "Memory    : $($report.Memory.UsedPercent)% used ($($report.Memory.FreeGB) GB free)"
    foreach ($disk in $report.Disks) {
        Write-Host "Disk $($disk.Drive)  : $($disk.UsedPercent)% used ($($disk.FreeGB) GB free)"
    }
    Write-Host ""
    Write-Host "Services:"
    $report.Services.GetEnumerator() | ForEach-Object {
        $color = if ($_.Value -eq "Running") { "Green" } else { "Red" }
        Write-Host "  $($_.Key): $($_.Value)" -ForegroundColor $color
    }
}
