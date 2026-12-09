# Maakt het domein en forest WS26-MVV.hogent aan op server1.
# Server1 wordt domeincontroller, Vagrant regelt de herstart

param(
    [Parameter(Mandatory = $true)]
    [string]$Wachtwoord
)

$ErrorActionPreference = 'Stop'
$domeinNaam = 'WS26-MVV.hogent'

if ($env:COMPUTERNAME -ne 'server1') {
    throw 'Dit script hoort op server1.'
}

# eerst nakijken of server1 al domeincontroller is
$computer = Get-CimInstance Win32_ComputerSystem
if ($computer.PartOfDomain) {
    if ($computer.Domain -ne $domeinNaam -or $computer.DomainRole -lt 4) {
        throw 'Server1 heeft niet de verwachte domeinrol.'
    }
    Write-Host 'Server1 is al domeincontroller.'
    return
}

$veiligWachtwoord = ConvertTo-SecureString $Wachtwoord -AsPlainText -Force
# De DNS-instellingen uit script 03 behouden we.
$instellingen = @{
    DomainName                    = $domeinNaam
    DomainNetbiosName             = 'WS26-MVV'
    DomainMode                    = 'Win2025'
    ForestMode                    = 'Win2025'
    InstallDns                    = $true
    CreateDnsDelegation           = $false
    SkipAutoConfigureDns          = $true
    # dit is het herstelwachtwoord voor AD
    SafeModeAdministratorPassword = $veiligWachtwoord
    NoRebootOnCompletion          = $true
    Force                         = $true
}
$resultaat = Install-ADDSForest @instellingen
if ($resultaat.Status -ne 'Success') {
    throw 'De domeinpromotie is niet geslaagd.'
}
Write-Host 'Domeinpromotie geslaagd. Vagrant voert nu de herstart uit.'
