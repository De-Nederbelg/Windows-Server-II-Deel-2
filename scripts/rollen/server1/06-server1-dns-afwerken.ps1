# Werkt de DNS-zones, A/PTR-records en AD-servicerecords af op server1
# Alleen de interne IP-adressen worden gebruikt.

$ErrorActionPreference = 'Stop'
$domeinNaam = 'WS26-MVV.hogent'
$forestZone = "_msdcs.$domeinNaam"
$reverseZone = '26.168.192.in-addr.arpa'
$dnsAdres = '192.168.26.10'
$dnsNaam = "server1.$domeinNaam"
$servers = @(
    @{ Naam = 'server1'; IP = '192.168.26.10' }
    @{ Naam = 'server2'; IP = '192.168.26.20' }
    @{ Naam = 'server3'; IP = '192.168.26.30' }
)

# ontbrekende zones aanmaken, updates mogen alleen beveiligd gebeuren
$zones = @(
    @{ Naam = $domeinNaam; Scope = 'Domain' }
    @{ Naam = $forestZone; Scope = 'Forest' }
    @{ Naam = $reverseZone; Scope = 'Domain' }
)
foreach ($zone in $zones) {
    if (-not (Get-DnsServerZone | Where-Object ZoneName -eq $zone.Naam)) {
        if ($zone.Naam -eq $reverseZone) {
            Add-DnsServerPrimaryZone -NetworkId '192.168.26.0/24' -ReplicationScope Domain -DynamicUpdate Secure
        }
        else {
            Add-DnsServerPrimaryZone -Name $zone.Naam -ReplicationScope $zone.Scope -DynamicUpdate Secure
        }
    }
    Set-DnsServerPrimaryZone -Name $zone.Naam -DynamicUpdate Secure
}

# Elke server krijgt een A-record en een PTR-record.
# A = naam naar IP, PTR = IP naar naam
foreach ($server in $servers) {
    $fqdn = "$($server.Naam).$domeinNaam"
    $octet = $server.IP.Split('.')[-1]
    $a = Get-DnsServerResourceRecord -ZoneName $domeinNaam |
        Where-Object { $_.HostName -eq $server.Naam -and $_.RecordType -eq 'A' }
    if (-not ($a | Where-Object { [string]$_.RecordData.IPv4Address -eq $server.IP })) {
        Add-DnsServerResourceRecordA -ZoneName $domeinNaam -Name $server.Naam -IPv4Address $server.IP
    }
    # eventuele NAT-adressen bij deze servernaam weghalen
    foreach ($record in ($a | Where-Object { [string]$_.RecordData.IPv4Address -ne $server.IP })) {
        Remove-DnsServerResourceRecord -ZoneName $domeinNaam -InputObject $record -Force
    }
    $ptr = Get-DnsServerResourceRecord -ZoneName $reverseZone |
        Where-Object { $_.HostName -eq $octet -and $_.RecordType -eq 'PTR' }
    if (-not ($ptr | Where-Object { $_.RecordData.PtrDomainName.TrimEnd('.') -eq $fqdn })) {
        Add-DnsServerResourceRecordPtr -ZoneName $reverseZone -Name $octet -PtrDomainName "$fqdn."
    }
    foreach ($record in ($ptr | Where-Object { $_.RecordData.PtrDomainName.TrimEnd('.') -ne $fqdn })) {
        Remove-DnsServerResourceRecord -ZoneName $reverseZone -InputObject $record -Force
    }
}

# server1 als nameserver toevoegen aan de drie zones
foreach ($zone in $zones) {
    $ns = Get-DnsServerResourceRecord -ZoneName $zone.Naam -RRType NS |
        Where-Object { $_.HostName -eq '@' -and $_.RecordData.NameServer.TrimEnd('.') -eq $dnsNaam }
    if (-not $ns) {
        Add-DnsServerResourceRecord -NS -ZoneName $zone.Naam -Name '@' -NameServer "$dnsNaam."
    }
}
$delegatie = Get-DnsServerResourceRecord -ZoneName $domeinNaam -RRType NS |
    Where-Object { $_.HostName -eq '_msdcs' -and $_.RecordData.NameServer.TrimEnd('.') -eq $dnsNaam }
if (-not $delegatie) {
    Add-DnsServerZoneDelegation -Name $domeinNaam -ChildZoneName '_msdcs' -NameServer $dnsNaam -IPAddress $dnsAdres
}


# Netlogon registreert de AD-servicerecords automatisch.
# De twee A-records zetten we zelf goed, anders kan het NAT-adres erin terechtkomen
$netlogonPad = 'HKLM:\SYSTEM\CurrentControlSet\Services\Netlogon\Parameters'
$oud = Get-ItemProperty $netlogonPad
$gewijzigd = $oud.UseDynamicDns -ne 1 -or $oud.RegisterDnsARecords -ne 0
New-ItemProperty $netlogonPad -Name UseDynamicDns -Value 1 -PropertyType DWord -Force | Out-Null
New-ItemProperty $netlogonPad -Name RegisterDnsARecords -Value 0 -PropertyType DWord -Force | Out-Null

$srv = Get-DnsServerResourceRecord -ZoneName $forestZone -Name '_ldap._tcp.dc' -RRType SRV -ErrorAction SilentlyContinue
if ($gewijzigd -or -not $srv) {
    # registratiecache opnieuw laten opbouwen
    # finally start de service terug, ook als het wissen van de cache mislukt.
    try {
        Stop-Service Netlogon
        $cache = "$env:SystemRoot\System32\Config\netlogon.dnb"
        if (Test-Path $cache) { Remove-Item $cache -Force }
    }
    finally {
        Start-Service Netlogon
    }
    & nltest.exe /dsregdns
    if ($LASTEXITCODE -ne 0) { throw 'Netlogon kon de DNS-registratie niet starten.' }
}

# het domein en de Global Catalog krijgen alleen het interne IP-adres
# De Global Catalog helpt AD om gegevens in het forest te vinden.
$adRecords = @(
    @{ Zone = $domeinNaam; Naam = '@' }
    @{ Zone = $forestZone; Naam = 'gc' }
)
foreach ($record in $adRecords) {
    $a = Get-DnsServerResourceRecord -ZoneName $record.Zone |
        Where-Object { $_.HostName -eq $record.Naam -and $_.RecordType -eq 'A' }
    if (-not ($a | Where-Object { [string]$_.RecordData.IPv4Address -eq $dnsAdres })) {
        Add-DnsServerResourceRecordA -ZoneName $record.Zone -Name $record.Naam -IPv4Address $dnsAdres
    }
    foreach ($fout in ($a | Where-Object { [string]$_.RecordData.IPv4Address -ne $dnsAdres })) {
        Remove-DnsServerResourceRecord -ZoneName $record.Zone -InputObject $fout -Force
    }
}

# Pas verdergaan als het LDAP-record bestaat, anders kunnen de andere VMs nog geen domeinlid worden
for ($poging = 1; $poging -le 24; $poging++) {
    $srv = Get-DnsServerResourceRecord -ZoneName $forestZone -Name '_ldap._tcp.dc' -RRType SRV -ErrorAction SilentlyContinue
    if ($srv) { break }
    Start-Sleep -Seconds 5
}
if (-not $srv) { throw 'Het LDAP-servicerecord ontbreekt nog. Controleer DNS op server1.' }
Clear-DnsClientCache
Write-Host 'Primaire DNS-zones en records ingesteld.'
