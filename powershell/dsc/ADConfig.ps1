# DSC configuration — promotes server to Active Directory Domain Controller

Configuration ADDomainController {
    param (
        [string]$NodeName        = "localhost",
        [string]$DomainName      = "corp.example.com",
        [string]$DomainNetbios   = "CORP",
        [PSCredential]$SafeModeAdminPassword,
        [PSCredential]$DomainAdminCredential
    )

    Import-DscResource -ModuleName PSDesiredStateConfiguration
    Import-DscResource -ModuleName ActiveDirectoryDsc

    Node $NodeName {

        WindowsFeature "ADDS" {
            Name   = "AD-Domain-Services"
            Ensure = "Present"
        }

        WindowsFeature "RSAT-ADDS" {
            Name   = "RSAT-AD-PowerShell"
            Ensure = "Present"
        }

        WindowsFeature "DNS" {
            Name   = "DNS"
            Ensure = "Present"
        }

        ADDomain "PrimaryDomain" {
            DomainName                    = $DomainName
            DomainNetBiosName             = $DomainNetbios
            Credential                    = $DomainAdminCredential
            SafemodeAdministratorPassword = $SafeModeAdminPassword
            ForestMode                    = "WinThreshold"
            DomainMode                    = "WinThreshold"
            DependsOn                     = @("[WindowsFeature]ADDS", "[WindowsFeature]DNS")
        }

        # Default OU structure
        ADOrganizationalUnit "ServersOU" {
            Name       = "Servers"
            Path       = "DC=corp,DC=example,DC=com"
            Ensure     = "Present"
            DependsOn  = "[ADDomain]PrimaryDomain"
        }

        ADOrganizationalUnit "UsersOU" {
            Name       = "Users"
            Path       = "DC=corp,DC=example,DC=com"
            Ensure     = "Present"
            DependsOn  = "[ADDomain]PrimaryDomain"
        }

        ADOrganizationalUnit "ServiceAccountsOU" {
            Name       = "ServiceAccounts"
            Path       = "DC=corp,DC=example,DC=com"
            Ensure     = "Present"
            DependsOn  = "[ADDomain]PrimaryDomain"
        }
    }
}
