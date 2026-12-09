# Installeert de vijf RSAT-tools voor AD, DNS, DHCP, GPO en CA-beheer op de client
# Alleen ontbrekende onderdelen worden via Windows Update toegevoegd.

$ErrorActionPreference = 'Stop'
$onderdelen = @(
    'Rsat.ActiveDirectory.DS-LDS.Tools~~~~0.0.1.0'
    'Rsat.Dns.Tools~~~~0.0.1.0'
    'Rsat.DHCP.Tools~~~~0.0.1.0'
    'Rsat.GroupPolicy.Management.Tools~~~~0.0.1.0'
    'Rsat.CertificateServices.Tools~~~~0.0.1.0'
)

# de lijst afgaan en alleen ontbrekende tools installeren
foreach ($naam in $onderdelen) {
    $onderdeel = Get-WindowsCapability -Online -Name $naam
    # InstallPending betekent dat Windows eerst nog moet herstarten.
    if ($onderdeel.State -eq 'InstallPending') {
        throw 'Herstart de client en herhaal provisioning rsat. Zie readme.pdf, pagina 7.'
    }
    if ($onderdeel.State -eq 'Installed') {
        Write-Host "Al geinstalleerd: $naam."
    }
    else {
        Write-Host "Installeren: $naam. Windows Update kan lang duren."
        $installatie = Add-WindowsCapability -Online -Name $naam
        if ($installatie.RestartNeeded) {
            throw 'Herstart de client en herhaal provisioning rsat. Zie readme.pdf, pagina 7.'
        }
    }
}
Write-Host 'De vijf RSAT-installatiestappen zijn uitgevoerd.'
