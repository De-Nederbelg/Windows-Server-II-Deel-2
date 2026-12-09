# Server2 krijgt een vast intern adres en registreert alleen dat adres in DNS
# De gateway blijft op de NAT-kaart.

$ErrorActionPreference = "Stop"

if ($env:COMPUTERNAME -ne "server2") {
    throw "Dit script moet binnen server2 worden uitgevoerd."
}

# vaste instellingen voor server2
$interneAdapter = "Ethernet 2"
$natAdapter = "Ethernet"
$ipAdres = "192.168.26.20"
$prefixLengte = 24

# als het adres er al op staat, hoeven we het niet opnieuw toe te voegen
$bestaandAdres = Get-NetIPAddress -InterfaceAlias $interneAdapter |
    Where-Object { $_.IPAddress -eq $ipAdres -and $_.PrefixLength -eq $prefixLengte }

if ($bestaandAdres) {
    Write-Host "Het adres $ipAdres/$prefixLengte staat al op $interneAdapter."
}
else {
    # Intern adres toevoegen zonder gateway. Internet loopt via NAT.
    New-NetIPAddress -InterfaceAlias $interneAdapter -IPAddress $ipAdres -PrefixLength $prefixLengte -AddressFamily IPv4 | Out-Null
    Write-Host "Ingesteld: $interneAdapter krijgt $ipAdres/$prefixLengte."
}

Set-NetIPInterface -InterfaceAlias $interneAdapter -AddressFamily IPv4 -Dhcp Disabled

# Alleen het interne adres mag in DNS komen
Set-DnsClient -InterfaceAlias $natAdapter -RegisterThisConnectionsAddress $false
Set-DnsClient -InterfaceAlias $interneAdapter -RegisterThisConnectionsAddress $true

Write-Host "DNS-registratie: NAT uit, interne adapter aan."

# resultaat tonen
Get-NetIPConfiguration -InterfaceAlias $interneAdapter
Get-DnsClient -InterfaceAlias $natAdapter, $interneAdapter |
    Select-Object InterfaceAlias, RegisterThisConnectionsAddress
