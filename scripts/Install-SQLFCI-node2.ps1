# Uitvoeren op server3 als domeinbeheerder.
# SQL Server Setup - AddNode: https://learn.microsoft.com/en-us/sql/database-engine/install-windows/install-sql-server-from-the-command-prompt?view=sql-server-ver17#add-node-parameters
$ErrorActionPreference = 'Stop'

if ($env:COMPUTERNAME -ne 'SERVER3') {
    throw 'Voer dit script alleen uit op server3.'
}
if (-not (Test-Path 'R:\setup.exe')) {
    throw 'De SQL Server ISO ontbreekt op R:.'
}

$role = Get-ClusterGroup -Name 'SQL Server (MSSQLSERVER)' -ErrorAction Stop
if ($role.State -ne 'Online' -or $role.OwnerNode.Name -ne 'server2') {
    throw 'De bestaande SQL Server-rol moet Online zijn op server2.'
}

$svcPassword = [System.Net.NetworkCredential]::new('', (Read-Host 'Wachtwoord van WS26-MVV\svc_sql' -AsSecureString)).Password

$setupParameters = @(
    '/Q'
    '/ACTION=AddNode'
    '/INSTANCENAME=MSSQLSERVER'
    '/SQLSVCACCOUNT=WS26-MVV\svc_sql'
    "/SQLSVCPASSWORD=$svcPassword"
    '/AGTSVCACCOUNT=WS26-MVV\svc_sql'
    "/AGTSVCPASSWORD=$svcPassword"
    '/FAILOVERCLUSTERIPADDRESSES=IPv4;192.168.26.51;Intern;255.255.255.0'
    '/CONFIRMIPDEPENDENCYCHANGE=0'
    '/IACCEPTSQLSERVERLICENSETERMS'
    '/INDICATEPROGRESS'
)

Set-Location 'R:\'
& 'R:\setup.exe' @setupParameters
Write-Host "SQL Setup exitcode: $LASTEXITCODE"
