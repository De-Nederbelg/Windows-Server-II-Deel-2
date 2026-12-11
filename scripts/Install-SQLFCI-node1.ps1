# Uitvoeren op server2 als domeinbeheerder.
# SQL Server Setup: https://learn.microsoft.com/en-us/sql/database-engine/install-windows/install-sql-server-from-the-command-prompt
$ErrorActionPreference = 'Stop'

if (-not (Test-Path 'R:\setup.exe')) {
    throw 'De SQL Server ISO ontbreekt op R:.'
}
if (-not (Test-Path 'S:\')) {
    throw 'SQLData (S:) is niet beschikbaar op server2.'
}

$svcPassword = [System.Net.NetworkCredential]::new('', (Read-Host 'Wachtwoord van WS26-MVV\svc_sql' -AsSecureString)).Password
$saPassword = [System.Net.NetworkCredential]::new('', (Read-Host 'Kies een wachtwoord voor het SQL-account sa' -AsSecureString)).Password

$setupParameters = @(
    '/Q'
    '/ACTION=InstallFailoverCluster'
    '/FEATURES=SQLENGINE'
    '/INSTANCENAME=MSSQLSERVER'
    '/FAILOVERCLUSTERDISKS=SQLData'
    '/FAILOVERCLUSTERNETWORKNAME=SQLFCI'
    '/FAILOVERCLUSTERIPADDRESSES=IPv4;192.168.26.51;Intern;255.255.255.0'
    '/INSTALLSQLDATADIR=S:\MSSQL'
    '/SQLSVCACCOUNT=WS26-MVV\svc_sql'
    "/SQLSVCPASSWORD=$svcPassword"
    '/AGTSVCACCOUNT=WS26-MVV\svc_sql'
    "/AGTSVCPASSWORD=$svcPassword"
    '/SQLSYSADMINACCOUNTS=WS26-MVV\Administrator'
    '/SECURITYMODE=SQL'
    "/SAPWD=$saPassword"
    '/IACCEPTSQLSERVERLICENSETERMS'
    '/INDICATEPROGRESS'
)

Set-Location 'R:\'
& 'R:\setup.exe' @setupParameters
Write-Host "SQL Setup exitcode: $LASTEXITCODE"
