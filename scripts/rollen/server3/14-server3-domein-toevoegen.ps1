# Voegt server3 toe aan het domein als gewone lidserver
# Vagrant regelt de herstart na het toevoegen.

param(
    [Parameter(Mandatory = $true)]
    [string]$Wachtwoord
)

$ErrorActionPreference = "Stop"

if ($env:COMPUTERNAME -ne "server3") {
    throw "Dit script moet binnen server3 worden uitgevoerd."
}

$domeinNaam = "WS26-MVV.hogent"
$domeinController = "server1.$domeinNaam"
$beheerder = "WS26-MVV\Administrator"

# eerst kijken of server3 al in het juiste domein zit
$computer = Get-CimInstance -ClassName Win32_ComputerSystem
if ($computer.DomainRole -ge 4) {
    throw "Server3 mag geen domeincontroller zijn."
}
if ($computer.PartOfDomain) {
    if ($computer.Domain -ne $domeinNaam) {
        throw "Server3 behoort al tot een ander domein: $($computer.Domain)."
    }
    Write-Host "Server3 is al toegevoegd aan $domeinNaam. Er wordt niet opnieuw toegevoegd."
    return
}


# aanmeldgegevens maken voor de domeinadministrator
$veiligWachtwoord = ConvertTo-SecureString -String $Wachtwoord -AsPlainText -Force
$aanmelding = New-Object -TypeName System.Management.Automation.PSCredential -ArgumentList $beheerder, $veiligWachtwoord

# Voeg server3 toe, de herstart gebeurt daarna via Vagrant.
$resultaat = Add-Computer -DomainName $domeinNaam -Server $domeinController -Credential $aanmelding -PassThru -Force
if (-not $resultaat.HasSucceeded) {
    throw "Server3 kon niet aan $domeinNaam worden toegevoegd."
}

$resultaat | Format-Table HasSucceeded, ComputerName -AutoSize
Write-Host "Domeintoevoeging uitgevoerd. De Vagrant-provisioner herstart deze VM hierna automatisch."
