# Autoriseert server3 in AD zodat die DHCP-adressen mag uitdelen

$ErrorActionPreference = 'Stop'
$dhcpNaam = 'server3.WS26-MVV.hogent'
# alleen de DHCP-beheertools zijn hier nodig, de DHCP-rol staat op server3
$installatie = Install-WindowsFeature -Name RSAT-DHCP
if (-not $installatie.Success) { throw 'Installatie van de DHCP-beheertools mislukt.' }
if ($installatie.RestartNeeded -eq 'Yes') { throw 'Herstart server1 en herhaal deze stap.' }

# Server3 alleen autoriseren als die nog niet in de AD-lijst staat.
if (-not (Get-DhcpServerInDC | Where-Object DnsName -eq $dhcpNaam)) {
    Add-DhcpServerInDC -DnsName $dhcpNaam -IPAddress '192.168.26.30'
}
Write-Host 'Server3 is geautoriseerd. Vagrant herstart hierna de DHCP-service op server3.'
