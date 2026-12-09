# Installeert het CA-webportaal op server3 via http://server3/certsrv
# Gebruikers melden zich aan met hun domeinaccount.

param(
    [Parameter(Mandatory = $true)]
    [string]$Wachtwoord
)

$ErrorActionPreference = 'Stop'
$siteNaam = 'Default Web Site'
$installatie = Install-WindowsFeature -Name ADCS-Web-Enrollment,Web-Scripting-Tools -IncludeManagementTools
if (-not $installatie.Success) { throw 'Installatie van Web Enrollment mislukt.' }
if ($installatie.RestartNeeded -eq 'Yes') { throw 'Herstart server3 en herhaal deze stap.' }
Import-Module WebAdministration

if (-not (Get-WebApplication -Site $siteNaam | Where-Object Path -eq '/CertSrv')) {
    $veiligWachtwoord = ConvertTo-SecureString $Wachtwoord -AsPlainText -Force
    $aanmelding = New-Object System.Management.Automation.PSCredential -ArgumentList 'WS26-MVV\Administrator',$veiligWachtwoord
    # Zonder aparte CAConfig gebruikt dit de CA die lokaal op server3 staat
    Install-AdcsWebEnrollment -Credential $aanmelding -Force
}

# Windows-aanmelding aan en anoniem aanmelden uit.
# Voor deel 1 gebruiken we HTTP, daarom wordt HTTPS hier niet verplicht
$locatie = "$siteNaam/CertSrv"
Set-WebConfigurationProperty -PSPath 'MACHINE/WEBROOT/APPHOST' -Location $locatie `
    -Filter 'system.webServer/security/authentication/windowsAuthentication' -Name enabled -Value $true
Set-WebConfigurationProperty -PSPath 'MACHINE/WEBROOT/APPHOST' -Location $locatie `
    -Filter 'system.webServer/security/authentication/anonymousAuthentication' -Name enabled -Value $false
Set-WebConfigurationProperty -PSPath 'MACHINE/WEBROOT/APPHOST' -Location $locatie `
    -Filter 'system.webServer/security/access' -Name sslFlags -Value 'None'

# HTTP-binding op poort 80 toevoegen als die ontbreekt
if (-not (Get-WebBinding -Name $siteNaam -Protocol http | Where-Object BindingInformation -eq '*:80:')) {
    New-WebBinding -Name $siteNaam -Protocol http -IPAddress '*' -Port 80
}
Set-Service W3SVC -StartupType Automatic
Start-Service W3SVC
Start-Service CertSvc
$webApp = Get-WebApplication -Site $siteNaam | Where-Object Path -eq '/CertSrv'
if ((Get-WebAppPoolState -Name $webApp.ApplicationPool).Value -ne 'Started') {
    Start-WebAppPool -Name $webApp.ApplicationPool
}
if ((Get-Website -Name $siteNaam).State -ne 'Started') { Start-Website -Name $siteNaam }
Write-Host 'Web Enrollment ingesteld. Script 23 laat HTTP op het interne netwerk toe.'
