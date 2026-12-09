# Stelt het vaste interne adres en de DNS-servers in op server3.
# Alleen het interne adres wordt in DNS geregistreerd

$ErrorActionPreference = "Stop"

if ($env:COMPUTERNAME -ne "server3") {
    throw "Dit script moet binnen server3 worden uitgevoerd."
}

$interneAdapter = "Ethernet 2"
$natAdapter = "Ethernet"
$ipAdres = "192.168.26.30"
$prefixLengte = 24
$dnsServers = @("192.168.26.10", "192.168.26.20")

# kijk eerst of het interne adres er al op staat
$bestaandAdres = Get-NetIPAddress -InterfaceAlias $interneAdapter |
    Where-Object { $_.IPAddress -eq $ipAdres -and $_.PrefixLength -eq $prefixLengte }

if ($bestaandAdres) {
    Write-Host "Het adres $ipAdres/$prefixLengte staat al op $interneAdapter."
}
else {
    # vast intern adres toevoegen, geen gateway op deze kaart
    New-NetIPAddress -InterfaceAlias $interneAdapter -IPAddress $ipAdres -PrefixLength $prefixLengte -AddressFamily IPv4 | Out-Null
    Write-Host "Ingesteld: $interneAdapter krijgt $ipAdres/$prefixLengte."
}
Set-NetIPInterface -InterfaceAlias $interneAdapter -AddressFamily IPv4 -Dhcp Disabled


# NAT mag niet in DNS komen, de interne kaart wel.
Set-DnsClient -InterfaceAlias $natAdapter -RegisterThisConnectionsAddress $false
Set-DnsClient -InterfaceAlias $interneAdapter -RegisterThisConnectionsAddress $true

# op beide kaarten de DNS-servers van het domein gebruiken
Set-DnsClientServerAddress -InterfaceAlias @($interneAdapter, $natAdapter) -ServerAddresses $dnsServers

# Geen extra DNS-servers ophalen via IPv6-DHCP op NAT
Set-NetIPInterface -InterfaceAlias $natAdapter -AddressFamily IPv6 -Dhcp Disabled
# DNS via IPv6-routermeldingen ook uitzetten, dat is een aparte instelling.
# IPv6 zelf blijft gewoon ingeschakeld
& netsh.exe interface ipv6 set interface "interface=$natAdapter" rabaseddnsconfig=disabled store=persistent | Out-Null
if ($LASTEXITCODE -ne 0) {
    throw "DNS via routeradvertenties kon niet worden uitgeschakeld op $natAdapter."
}
Clear-DnsClientCache


Write-Host "Netwerkinstellingen toegepast."
