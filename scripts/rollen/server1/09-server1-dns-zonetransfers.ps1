# Staat zoneoverdracht van de drie DNS-zones op server1 naar server2 toe.
# server2 krijgt ook een melding als een zone wijzigt

$ErrorActionPreference = "Stop"

if ($env:COMPUTERNAME -ne "server1") {
    throw "Dit script moet binnen server1 worden uitgevoerd."
}

$domeinNaam = "WS26-MVV.hogent"
$secundairAdres = "192.168.26.20"
$secundaireServer = "server2.$domeinNaam"
$zones = @($domeinNaam, "_msdcs.$domeinNaam", "26.168.192.in-addr.arpa")

foreach ($zoneNaam in $zones) {
    $zone = Get-DnsServerZone -Name $zoneNaam
    if ($zone.ZoneType -ne "Primary") {
        throw "$zoneNaam moet op server1 een primaire zone zijn."
    }

    # server2 ook als nameserver toevoegen
    $nameserver = Get-DnsServerResourceRecord -ZoneName $zoneNaam -RRType NS |
        Where-Object { $_.HostName -eq "@" -and $_.RecordData.NameServer.TrimEnd(".") -eq $secundaireServer }

    if (-not $nameserver) {
        Add-DnsServerResourceRecord -ZoneName $zoneNaam -Name "@" -NS -NameServer "$secundaireServer."
    }

    # Alleen server2 mag een kopie van de zone ophalen.
    # Notify stuurt een melding naar server2 als de zone verandert
    Set-DnsServerPrimaryZone -Name $zoneNaam `
        -SecureSecondaries TransferToSecureServers -SecondaryServers $secundairAdres `
        -Notify NotifyServers -NotifyServers $secundairAdres

    Write-Host "Zoneoverdracht en meldingen ingesteld: $zoneNaam -> $secundairAdres."
}


# server2 ook toevoegen aan de delegatie voor _msdcs
# Zo verwijst de domeinzone voor die aparte zone naar beide DNS-servers.
$delegatie = Get-DnsServerResourceRecord -ZoneName $domeinNaam -RRType NS |
    Where-Object { $_.HostName -eq "_msdcs" -and $_.RecordData.NameServer.TrimEnd(".") -eq $secundaireServer }

if (-not $delegatie) {
    Add-DnsServerResourceRecord -ZoneName $domeinNaam -Name "_msdcs" -NS -NameServer "$secundaireServer."
}


Write-Host "Zonetransfers en automatische meldingen naar server2 ingesteld."
