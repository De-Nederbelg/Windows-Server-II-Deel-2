# Maakt Administrator op server1 klaar met het gekozen wachtwoord
# Dit account wordt na de promotie de domeinadministrator.

#requires -RunAsAdministrator

param(
    [Parameter(Mandatory = $true)]
    [string]$Wachtwoord
)

$ErrorActionPreference = 'Stop'

if ($env:COMPUTERNAME -ne 'server1') {
    throw 'Dit script hoort op server1.'
}
if ((Get-CimInstance Win32_ComputerSystem).PartOfDomain) {
    throw 'Deze voorbereiding moet VOOR de domeinpromotie gebeuren.'
}

$veiligWachtwoord = ConvertTo-SecureString $Wachtwoord -AsPlainText -Force
# het ingebouwde Administrator-account heeft een SID die eindigt op -500
# Zo weten we zeker dat we het juiste lokale account aanpassen.
$administrator = Get-LocalUser | Where-Object { $_.SID -match '-500$' }
if (-not $administrator -or $administrator.Name -ne 'Administrator') {
    throw 'Het verwachte Administrator-account ontbreekt.'
}
Set-LocalUser -SID $administrator.SID -Password $veiligWachtwoord
Enable-LocalUser -SID $administrator.SID
Write-Host 'Administrator is voorbereid voor de domeinpromotie.'
