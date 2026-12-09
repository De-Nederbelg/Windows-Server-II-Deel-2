# Laat de client zijn interne IP-adres en DNS via DHCP ophalen bij server3
# Op de NAT-kaart gebruikt hij ook de DNS-servers van het domein.

$ErrorActionPreference = "Stop"

if ($env:COMPUTERNAME -ne "client") {
    throw "Dit script moet binnen de client worden uitgevoerd."
}

$interneAdapter = "Ethernet 2"
$natAdapter = "Ethernet"
$dnsServers = @("192.168.26.10", "192.168.26.20")
$adapters = @($interneAdapter, $natAdapter)

# de client mag zichzelf niet registreren in DNS
Set-DnsClient -InterfaceAlias $adapters -RegisterThisConnectionsAddress $false

# intern IP en DNS automatisch laten ophalen bij server3
Set-NetIPInterface -InterfaceAlias $interneAdapter -AddressFamily IPv4 -Dhcp Enabled
Set-DnsClientServerAddress -InterfaceAlias $interneAdapter -ResetServerAddresses

# Ook op de NAT-kaart de DNS-servers van het domein gebruiken.
# Zo blijft het domein vindbaar als Windows de NAT-kaart kiest
# Het IP-adres en de gateway blijven wel van NAT-DHCP komen.
Set-DnsClientServerAddress -InterfaceAlias $natAdapter -ServerAddresses $dnsServers

# voorkomen dat NAT via IPv6 andere DNS-servers toevoegt
# IPv6 zelf blijft aan.
Set-NetIPInterface -InterfaceAlias $natAdapter -AddressFamily IPv6 -Dhcp Disabled
& netsh.exe interface ipv6 set interface "interface=$natAdapter" rabaseddnsconfig=disabled store=persistent | Out-Null
if ($LASTEXITCODE -ne 0) {
    throw "DNS via routeradvertenties kon niet worden uitgeschakeld op $natAdapter."
}

# IPv6-DNS-lijst leegmaken, we gebruiken hier de IPv4-adressen van de domein-DNS
foreach ($adapter in $adapters) {
    & netsh.exe interface ipv6 set dnsservers "name=$adapter" source=static address=none register=none validate=no | Out-Null
    if ($LASTEXITCODE -ne 0) {
        throw "De IPv6-DNS-lijst kon niet worden leeggemaakt op $adapter."
    }
}
Clear-DnsClientCache


Write-Host "Netwerkinstellingen toegepast."
