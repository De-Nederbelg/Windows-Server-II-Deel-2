# Voegt de Windows-client toe aan WS26-MVV.hogent.
# Vagrant herstart de client daarna

param(
    [Parameter(Mandatory = $true)]
    [string]$Wachtwoord
)

$ErrorActionPreference = "Stop"

if ($env:COMPUTERNAME -ne "client") {
    throw "Dit script moet binnen de client worden uitgevoerd."
}

$domeinNaam = "WS26-MVV.hogent"
$domeinController = "server1.$domeinNaam"
$beheerder = "WS26-MVV\Administrator"

$computer = Get-CimInstance -ClassName Win32_ComputerSystem
if ($computer.DomainRole -gt 1) {
    throw "Dit script is bedoeld voor een Windows-client."
}

# niet opnieuw toevoegen als de client al lid is van het juiste domein
if ($computer.PartOfDomain) {
    if ($computer.Domain -ne $domeinNaam) {
        throw "De client behoort al tot een ander domein: $($computer.Domain)."
    }
    Write-Host "De client is al toegevoegd aan $domeinNaam."
    return
}


# aanmelden met de domeinadministrator om de client toe te voegen
$veiligWachtwoord = ConvertTo-SecureString -String $Wachtwoord -AsPlainText -Force
$aanmelding = New-Object -TypeName System.Management.Automation.PSCredential -ArgumentList $beheerder, $veiligWachtwoord

# Client toevoegen, Vagrant regelt daarna de herstart.
$resultaat = Add-Computer -DomainName $domeinNaam -Server $domeinController -Credential $aanmelding -PassThru -Force
if (-not $resultaat.HasSucceeded) {
    throw "De client kon niet aan $domeinNaam worden toegevoegd."
}

$resultaat | Format-Table HasSucceeded, ComputerName -AutoSize
Write-Host "Domeintoevoeging uitgevoerd. De Vagrant-provisioner herstart deze VM hierna automatisch."
