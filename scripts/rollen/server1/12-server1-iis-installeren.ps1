# Installeert IIS op server1 met een Hello World-pagina
# Maakt ook de DNS-alias intranet aan.

$ErrorActionPreference = 'Stop'
$domeinNaam = 'WS26-MVV.hogent'
$installatie = Install-WindowsFeature -Name Web-Server -IncludeManagementTools
if (-not $installatie.Success) { throw 'Installatie van IIS mislukt.' }
if ($installatie.RestartNeeded -eq 'Yes') { throw 'Herstart server1 en herhaal deze stap.' }

# IIS gebruikt index.html als startpagina
$pagina = @'
<!doctype html>
<html lang="nl">
<head><meta charset="utf-8"><title>Intranet</title></head>
<body><h1>Hello World</h1></body>
</html>
'@
Set-Content -Path 'C:\inetpub\wwwroot\index.html' -Value $pagina -Encoding UTF8
Set-Service W3SVC -StartupType Automatic
Start-Service W3SVC

# De alias intranet laat verwijzen naar server1.
$alias = Get-DnsServerResourceRecord -ZoneName $domeinNaam |
    Where-Object HostName -eq 'intranet'
if (-not $alias) {
    Add-DnsServerResourceRecordCName -ZoneName $domeinNaam -Name 'intranet' -HostNameAlias "server1.$domeinNaam."
}
Write-Host "Intranet ingesteld: http://intranet.$domeinNaam"
