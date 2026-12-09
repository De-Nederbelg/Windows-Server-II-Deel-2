# nr02: installeert AD DS en DNS op server1, inclusief de beheertools.

# nakijken en start

$ErrorActionPreference = "Stop"

if ($env:COMPUTERNAME -ne "server1") {
    throw "Script is voor server1!!"
}

# Kijkt of script 01 wel de netwerkinstellingen heeft gecomplete (zekerheid)
$vastAdres = Get-NetIPAddress -InterfaceAlias "Ethernet 2" -AddressFamily IPv4 |
    Where-Object { $_.IPAddress -eq "192.168.26.10" -and $_.PrefixLength -eq 24 }

if (-not $vastAdres) {
    throw "Het static adres 192.168.26.10 /24 ontbreekt, 01-server1-netwerk.ps1 niet uitgevoerd"
}

# Effectieve script met aanpassingen

# De rollen die we tegelijkerteid installeren
$rollen = "AD-Domain-Services", "DNS"

Write-Host "De rollen AD DS en DNS worden geinstalleerd."

# Voeg ook de bijhorende beheertools toe, waaronder PowerShell-modules.

# Een eventuele herstart voeren we afzonderlijk via Vagrant uit.
$resultaat = Install-WindowsFeature -Name $rollen -IncludeManagementTools

# Toon of de installatie geslaagd is en of Windows een herstart nodig heeft.
$resultaat

# Extra

# zou nooit moeten gebeuren in normaal verloop
if (-not $resultaat.Success) {
    throw "De installatie van AD DS en DNS is niet gelukt."
}

# Normaal niet nodig, maar als Windows toch een herstart vereist:
if ($resultaat.RestartNeeded -eq "Yes") {
    throw 'Herstart server1 met "vagrant reload server1 --provision".'
}