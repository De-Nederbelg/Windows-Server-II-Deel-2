# Installeert DNS op server2 en haalt de drie zones op als secundaire zones
# Server1 blijft de primaire DNS-server.

$ErrorActionPreference = 'Stop'
$primaireDNS = '192.168.26.10'
$serverIP = '192.168.26.20'
$zones = @('WS26-MVV.hogent', '_msdcs.WS26-MVV.hogent', '26.168.192.in-addr.arpa')

$installatie = Install-WindowsFeature -Name DNS -IncludeManagementTools
if (-not $installatie.Success) { throw 'Installatie van DNS mislukt.' }
if ($installatie.RestartNeeded -eq 'Yes') { throw 'Herstart server2 en herhaal deze stap.' }

Set-DnsServerForwarder -IPAddress '8.8.8.8'

# drie secundaire zones aanmaken, met server1 als bron
# De zonegegevens worden automatisch opgehaald, die vullen we hier niet zelf in.
foreach ($naam in $zones) {
    if (-not (Get-DnsServerZone | Where-Object ZoneName -eq $naam)) {
        Add-DnsServerSecondaryZone -Name $naam -ZoneFile "$naam.dns" -MasterServers $primaireDNS
    }
    else {
        Set-DnsServerSecondaryZone -Name $naam -MasterServers $primaireDNS
    }
}

# server1 blijft de eerste DNS-server, ook als de zoneoverdracht nog bezig is
Set-DnsClientServerAddress -InterfaceAlias 'Ethernet','Ethernet 2' -ServerAddresses $primaireDNS,$serverIP,'::1'

# Alleen intern luisteren, daarna DNS herstarten.
$instellingen = Get-DnsServerSetting -All
$instellingen.ListeningIPAddress = @($serverIP)
Set-DnsServerSetting -InputObject $instellingen
Restart-Service DNS
(Get-Service DNS).WaitForStatus('Running', [TimeSpan]::FromMinutes(2))
Clear-DnsClientCache
Write-Host 'Secundaire DNS ingesteld. Server2 haalt de zonegegevens automatisch op bij server1.'
