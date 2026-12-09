# Installeert op server3 een Enterprise Root CA voor het domein.
# Deze CA geeft certificaten uit en heeft een eigen rootcertificaat

param(
    [Parameter(Mandatory = $true)]
    [string]$Wachtwoord
)

$ErrorActionPreference = 'Stop'
$caNaam = 'WS26-MVV-CA'
$installatie = Install-WindowsFeature -Name ADCS-Cert-Authority -IncludeManagementTools
if (-not $installatie.Success) { throw 'Installatie van de CA-rol mislukt.' }
if ($installatie.RestartNeeded -eq 'Yes') { throw 'Herstart server3 en herhaal deze stap.' }

# eerst nakijken of deze CA al bestaat, anders niet opnieuw installeren
$configPad = 'HKLM:\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration'
$bestaandeCA = $null
if (Test-Path $configPad) {
    $bestaandeCA = (Get-ItemProperty $configPad).Active
}
if ($bestaandeCA -and $bestaandeCA -ne $caNaam) { throw 'Er bestaat al een andere CA.' }
if (-not $bestaandeCA) {
    $veiligWachtwoord = ConvertTo-SecureString $Wachtwoord -AsPlainText -Force
    $aanmelding = New-Object System.Management.Automation.PSCredential -ArgumentList 'WS26-MVV\Administrator',$veiligWachtwoord
    # Root betekent dat deze CA haar eigen rootcertificaat ondertekent
    # Enterprise koppelt de CA aan Active Directory.
    Install-AdcsCertificationAuthority -CAType EnterpriseRootCA -CACommonName $caNaam `
        -CryptoProviderName 'RSA#Microsoft Software Key Storage Provider' -KeyLength 2048 `
        -HashAlgorithmName SHA256 -ValidityPeriod Years -ValidityPeriodUnits 5 -Credential $aanmelding -Force
}
Set-Service CertSvc -StartupType Automatic
Start-Service CertSvc
Write-Host "CA ingesteld: $caNaam."
