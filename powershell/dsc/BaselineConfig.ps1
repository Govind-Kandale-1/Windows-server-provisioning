# DSC configuration — applies security baseline, disables unnecessary services,
# sets audit policies and time sync. Run on all Windows Server roles.

Configuration BaselineConfig {
    param (
        [string]$NodeName = "localhost"
    )

    Import-DscResource -ModuleName PSDesiredStateConfiguration

    Node $NodeName {

        # Disable unnecessary services
        Service "DisableFax" {
            Name        = "Fax"
            State       = "Stopped"
            StartupType = "Disabled"
        }

        Service "DisablePrintSpooler" {
            Name        = "Spooler"
            State       = "Stopped"
            StartupType = "Disabled"
        }

        Service "DisableRemoteRegistry" {
            Name        = "RemoteRegistry"
            State       = "Stopped"
            StartupType = "Disabled"
        }

        Service "DisableXboxServices" {
            Name        = "XblAuthManager"
            State       = "Stopped"
            StartupType = "Disabled"
        }

        # Enable critical services
        Service "EnableWindowsFirewall" {
            Name        = "MpsSvc"
            State       = "Running"
            StartupType = "Automatic"
        }

        Service "EnableWindowsDefender" {
            Name        = "WinDefend"
            State       = "Running"
            StartupType = "Automatic"
        }

        Service "EnableSSMAgent" {
            Name        = "AmazonSSMAgent"
            State       = "Running"
            StartupType = "Automatic"
        }

        # Registry — security settings
        Registry "DisableLMHash" {
            Key       = "HKLM:\SYSTEM\CurrentControlSet\Control\Lsa"
            ValueName = "NoLMHash"
            ValueData = "1"
            ValueType = "Dword"
            Ensure    = "Present"
        }

        Registry "EnableNTLMv2" {
            Key       = "HKLM:\SYSTEM\CurrentControlSet\Control\Lsa"
            ValueName = "LmCompatibilityLevel"
            ValueData = "5"
            ValueType = "Dword"
            Ensure    = "Present"
        }

        Registry "DisableAutorun" {
            Key       = "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer"
            ValueName = "NoDriveTypeAutoRun"
            ValueData = "255"
            ValueType = "Dword"
            Ensure    = "Present"
        }

        Registry "EnableUAC" {
            Key       = "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System"
            ValueName = "EnableLUA"
            ValueData = "1"
            ValueType = "Dword"
            Ensure    = "Present"
        }

        Registry "DisableSMBv1" {
            Key       = "HKLM:\SYSTEM\CurrentControlSet\Services\LanmanServer\Parameters"
            ValueName = "SMB1"
            ValueData = "0"
            ValueType = "Dword"
            Ensure    = "Present"
        }

        Registry "EnableSMBEncryption" {
            Key       = "HKLM:\SYSTEM\CurrentControlSet\Services\LanmanServer\Parameters"
            ValueName = "EncryptData"
            ValueData = "1"
            ValueType = "Dword"
            Ensure    = "Present"
        }

        # Firewall — block legacy protocols
        Script "DisableNetBIOS" {
            GetScript  = { return @{ Result = "" } }
            TestScript = { return $false }
            SetScript  = {
                $adapters = Get-WmiObject Win32_NetworkAdapterConfiguration
                foreach ($adapter in $adapters) {
                    $adapter.SetTcpipNetbios(2) | Out-Null
                }
            }
        }

        # Windows time sync
        Script "ConfigureTimeSync" {
            GetScript  = { return @{ Result = (w32tm /query /source) } }
            TestScript = { return $false }
            SetScript  = {
                w32tm /config /manualpeerlist:"time.windows.com" /syncfromflags:manual /reliable:YES /update
                Restart-Service w32tm
                w32tm /resync
            }
        }
    }
}

BaselineConfig -OutputPath "C:\DSC\BaselineConfig"
Start-DscConfiguration -Path "C:\DSC\BaselineConfig" -Wait -Verbose -Force
