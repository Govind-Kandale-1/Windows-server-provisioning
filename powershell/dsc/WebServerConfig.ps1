# DSC configuration — installs and configures IIS with security hardening

Configuration WebServerConfig {
    param (
        [string]$NodeName   = "localhost",
        [string]$SiteName   = "DefaultWebSite",
        [string]$SitePath   = "C:\inetpub\wwwroot",
        [int]$HttpsPort     = 443
    )

    Import-DscResource -ModuleName PSDesiredStateConfiguration
    Import-DscResource -ModuleName xWebAdministration

    Node $NodeName {

        # Install IIS and required features
        WindowsFeature "IIS" {
            Name   = "Web-Server"
            Ensure = "Present"
        }

        WindowsFeature "IIS-ManagementConsole" {
            Name      = "Web-Mgmt-Console"
            Ensure    = "Present"
            DependsOn = "[WindowsFeature]IIS"
        }

        WindowsFeature "IIS-ASPNET45" {
            Name      = "Web-Asp-Net45"
            Ensure    = "Present"
            DependsOn = "[WindowsFeature]IIS"
        }

        WindowsFeature "IIS-HttpRedirect" {
            Name      = "Web-Http-Redirect"
            Ensure    = "Present"
            DependsOn = "[WindowsFeature]IIS"
        }

        WindowsFeature "IIS-RequestFiltering" {
            Name      = "Web-Filtering"
            Ensure    = "Present"
            DependsOn = "[WindowsFeature]IIS"
        }

        # Create site directory
        File "SiteDirectory" {
            DestinationPath = $SitePath
            Type            = "Directory"
            Ensure          = "Present"
        }

        # Configure default website
        xWebsite "DefaultSite" {
            Name            = $SiteName
            State           = "Started"
            PhysicalPath    = $SitePath
            DependsOn       = "[WindowsFeature]IIS"
            BindingInfo     = @(
                MSFT_xWebBindingInformation {
                    Protocol = "HTTP"
                    Port     = 80
                }
                MSFT_xWebBindingInformation {
                    Protocol = "HTTPS"
                    Port     = $HttpsPort
                }
            )
        }

        # IIS security hardening via registry
        Registry "RemoveServerHeader" {
            Key       = "HKLM:\SYSTEM\CurrentControlSet\Services\HTTP\Parameters"
            ValueName = "DisableServerHeader"
            ValueData = "1"
            ValueType = "Dword"
            Ensure    = "Present"
            DependsOn = "[WindowsFeature]IIS"
        }

        Registry "DisableDirectoryBrowsing" {
            Key       = "HKLM:\SOFTWARE\Microsoft\InetStp"
            ValueName = "DirectoryBrowse"
            ValueData = "0"
            ValueType = "Dword"
            Ensure    = "Present"
        }

        # Start IIS
        Service "W3SVC" {
            Name        = "W3SVC"
            State       = "Running"
            StartupType = "Automatic"
            DependsOn   = "[WindowsFeature]IIS"
        }
    }
}

WebServerConfig -OutputPath "C:\DSC\WebServerConfig"
Start-DscConfiguration -Path "C:\DSC\WebServerConfig" -Wait -Verbose -Force
