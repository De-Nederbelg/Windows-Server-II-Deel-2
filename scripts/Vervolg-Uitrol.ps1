# Voert na vagrant up de overige installatiestappen in de juiste volgorde uit
# Alle VMs blijven draaien; als een stap mislukt stopt de uitrol.

$ErrorActionPreference = 'Stop'
Set-Location -LiteralPath $PSScriptRoot

function Start-VagrantStap {
    param([string[]]$Argumenten)
    # niet elke melding op stderr betekent dat Vagrant gefaald heeft
    # Daarom kijken we naar de exitcode om te weten of we verder mogen.
    $ErrorActionPreference = 'Continue'
    & vagrant @Argumenten
    if ($LASTEXITCODE -ne 0) {
        throw "Vagrant-stap mislukt: vagrant $($Argumenten -join ' '). Bekijk de uitvoer."
    }
}


# Deze variabele voorkomt dat het vervolg zichzelf opnieuw blijft starten
$vorigeVervolgStatus = $env:WS2_VERVOLG_ACTIEF
$env:WS2_VERVOLG_ACTIEF = '1'
try {
    if (Test-Path '.vagrant\uitrol-klaar.txt') { Remove-Item '.vagrant\uitrol-klaar.txt' }

    # pad naar VirtualBox op de host
    $vbox = Join-Path $env:ProgramFiles 'Oracle\VirtualBox\VBoxManage.exe'
    if (-not (Test-Path -LiteralPath $vbox)) {
        throw 'Pas het pad naar VBoxManage.exe aan als VirtualBox elders is geinstalleerd.'
    }
    $idPad = '.vagrant\machines\server1\virtualbox\id'
    if (-not (Test-Path -LiteralPath $idPad)) { throw 'Voer eerst vagrant up uit in deze map.' }
    $id = (Get-Content -LiteralPath $idPad -Raw).Trim()
    $info = @(& $vbox showvminfo $id --machinereadable)
    if ($LASTEXITCODE -ne 0) {
        throw 'De VM server1 van dit project kon niet worden gelezen.'
    }

    # Zoek het interne netwerk en schakel daar VirtualBox-DHCP uit.
    # Anders kan de client een adres van de verkeerde DHCP-server krijgen
    $adapterRegel = $info | Where-Object { $_ -like 'hostonlyadapter2=*' }
    if ($info -contains 'nic2="hostonly"' -and $adapterRegel -match '^hostonlyadapter2="(.+)"$') {
        $adapterNaam = $Matches[1]
    }
    else {
        throw 'De host-only adapter van server1 kon niet worden bepaald.'
    }
    $dhcpNetwerk = "HostInterfaceNetworking-$adapterNaam"
    $dhcpServers = @(& $vbox list dhcpservers)
    if ($LASTEXITCODE -ne 0) { throw 'De DHCP-configuratie van VirtualBox kon niet worden gelezen.' }
    $dhcpBestaat = $dhcpServers | Where-Object {
        $_ -match '^NetworkName:\s+(.+)$' -and $Matches[1].Trim() -eq $dhcpNetwerk
    }
    if ($dhcpBestaat) {
        & $vbox dhcpserver modify "--interface=$adapterNaam" --disable
        if ($LASTEXITCODE -ne 0) { throw 'De ingebouwde DHCP-server van VirtualBox kon niet worden uitgeschakeld.' }
        Write-Host "VirtualBox-DHCP uitgeschakeld voor $adapterNaam."
    }

    if (-not (Test-Path '.vagrant\server1-domein.txt')) {
        if (-not (Test-Path '.vagrant\server1-beheer.txt')) {
            # eerst Administrator klaarmaken, daarna pas de aanmelding wisselen
            # Het bestandje in .vagrant onthoudt dat deze stap gelukt is.
            Start-VagrantStap @('provision', 'server1', '--provision-with', 'mappen,basis')
            Set-Content '.vagrant\server1-beheer.txt' 'Administrator voorbereid door script 04.' -Encoding ASCII
        }
        Write-Host 'Server1: domein aanmaken en herstarten via Vagrant.'
        Start-VagrantStap @('provision', 'server1', '--provision-with', 'mappen,kopie-05-server1-domein-aanmaken,domeinpromotie')
    }

    Write-Host '1/5 - Server1: DNS, gebruikers en IIS.'
    Start-VagrantStap @('up', 'server1', '--provision')
    Start-VagrantStap @('provision', 'server1', '--provision-with', 'afwerken')
    # server1 is nu klaar, vanaf hier aanmelden met de domeinnaam
    Set-Content '.vagrant\server1-domein.txt' 'Server1 afgewerkt; gebruik WS26-MVV\Administrator.' -Encoding ASCII

    Write-Host '2/5 - Server3: domeinlid, DHCP, CA en Web Enrollment.'
    Start-VagrantStap @('up', 'server3', '--provision')
    Start-VagrantStap @('provision', 'server1', '--provision-with', 'ca-dhcp')
    Start-VagrantStap @('provision', 'server3', '--provision-with', 'beleid')

    Write-Host '3/5 - Server2: secundaire DNS en domeinlidmaatschap.'
    Start-VagrantStap @('up', 'server2', '--provision')

    Write-Host '4/5 - Client: DHCP, domeinlidmaatschap en groepsbeleid.'
    Start-VagrantStap @('up', 'client', '--provision')

    Write-Host '5/5 - Client: RSAT installeren.'
    Start-VagrantStap @('provision', 'client', '--provision-with', 'rsat')
    # Windows kan bij het installeren extra deelregels aanzetten.
    # Daarom passen we de firewall op het einde nog eens toe
    foreach ($naam in @('server1', 'server2', 'server3')) {
        Start-VagrantStap @('provision', $naam, '--provision-with', 'firewall')
    }
    Start-VagrantStap @('status')
    Write-Host 'Uitrolstappen uitgevoerd.'
    Set-Content '.vagrant\uitrol-klaar.txt' 'Uitrolstappen voltooid; functies controleren' -Encoding ASCII
}
finally {
    # ook bij een fout krijgt de variabele haar vorige waarde terug
    $env:WS2_VERVOLG_ACTIEF = $vorigeVervolgStatus
}
