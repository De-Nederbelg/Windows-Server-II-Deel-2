# nr01: voegt het vaste interne adres toe op de host-only kaart van server1
# Op deze kaart komt geen gateway, internet loopt via NAT.

# Volgorde dat het wordt uitgevoerd is belangerijk dus willen we niet dat hij doorgaat als iets fout gaat
$ErrorActionPreference = "Stop"

# Checkt of hij wel uitvoert op juiste plek
if ($env:COMPUTERNAME -ne "server1") {
    throw "Script is voor server1!!"
}

# Instellingen van netwerkadapter.
$interneAdapter = "Ethernet 2"
$ipAdres = "192.168.26.10"
$prefixLengte = 24

# Als het al correct ingesteld zou geweest zijn dan doet hij het niet opnieuw
$bestaandAdres = Get-NetIPAddress -InterfaceAlias $interneAdapter -AddressFamily IPv4 |
    Where-Object { $_.IPAddress -eq $ipAdres -and $_.PrefixLength -eq $prefixLengte }

if ($bestaandAdres) {
    Write-Host "Het adres $ipAdres/$prefixLengte staat al op $interneAdapter."
}
else {
    # Instellen statisch IP-Address Server1 host-only zonder internet dus geen gateway
    # Out-Null verbergt de uitvoer, niet de errors

    New-NetIPAddress `
        -InterfaceAlias $interneAdapter `
        -IPAddress $ipAdres `
        -PrefixLength $prefixLengte `
        -AddressFamily IPv4 | Out-Null

    Write-Host "Ingesteld: $interneAdapter krijgt $ipAdres/$prefixLengte."
}

# Toon het resultaat de configuratie.
Get-NetIPConfiguration -InterfaceAlias $interneAdapter
