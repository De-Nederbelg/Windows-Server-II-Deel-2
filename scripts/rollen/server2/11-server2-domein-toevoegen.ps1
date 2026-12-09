# Voegt server2 toe aan WS26-MVV.hogent als gewone lidserver.
# Wacht eerst tot het domein via DNS te vinden is, herstart gaat via Vagrant

param(
    [Parameter(Mandatory = $true)]
    [string]$Wachtwoord
)

$ErrorActionPreference = "Stop"

if ($env:COMPUTERNAME -ne "server2") {
    throw "Dit script moet binnen server2 worden uitgevoerd."
}

$domeinNaam = "WS26-MVV.hogent"
$domeinController = "server1.$domeinNaam"
$beheerder = "WS26-MVV\Administrator"

# checken of server2 al in het juiste domein zit
$computer = Get-CimInstance -ClassName Win32_ComputerSystem
if ($computer.DomainRole -ge 4) {
    throw "Server2 mag geen domeincontroller zijn."
}
if ($computer.PartOfDomain) {
    if ($computer.Domain -ne $domeinNaam) {
        throw "Server2 behoort al tot een ander domein: $($computer.Domain)."
    }
    Write-Host "Server2 is al toegevoegd aan $domeinNaam. Er wordt niet opnieuw toegevoegd."
    return
}

# DNS is net herstart, dus de records zijn misschien nog niet meteen beschikbaar.
# Wacht tot de naam van server1 en het LDAP-record gevonden worden
$dnsKlaar = $false
for ($poging = 1; $poging -le 12; $poging++) {
    Clear-DnsClientCache
    $adres = Resolve-DnsName -Name $domeinController -Type A -DnsOnly -ErrorAction SilentlyContinue
    $ldap = Resolve-DnsName -Name "_ldap._tcp.dc._msdcs.$domeinNaam" -Type SRV -DnsOnly -ErrorAction SilentlyContinue
    $dnsKlaar = ($adres.IPAddress -contains '192.168.26.10') -and ($ldap.Type -contains 'SRV')
    if ($dnsKlaar) { break }
    Write-Host 'Wachten tot server1 en de domeinservice via DNS vindbaar zijn...'
    if ($poging -lt 12) { Start-Sleep -Seconds 5 }
}
if (-not $dnsKlaar) {
    throw 'Server1 of het LDAP-servicerecord is nog niet via DNS vindbaar. Controleer DNS voordat server2 domeinlid wordt.'
}

# Wachtwoord omzetten en samen met de beheerder doorgeven aan Add-Computer.
$veiligWachtwoord = ConvertTo-SecureString -String $Wachtwoord -AsPlainText -Force
$aanmelding = New-Object -TypeName System.Management.Automation.PSCredential -ArgumentList $beheerder, $veiligWachtwoord

# Server2 toevoegen. Vagrant herstart de VM na dit script
$resultaat = Add-Computer -DomainName $domeinNaam -Server $domeinController -Credential $aanmelding -PassThru -Force
if (-not $resultaat.HasSucceeded) {
    throw "Server2 kon niet aan $domeinNaam worden toegevoegd."
}

$resultaat | Format-Table HasSucceeded, ComputerName -AutoSize
Write-Host "Domeintoevoeging uitgevoerd. De Vagrant-provisioner herstart deze VM hierna automatisch."
