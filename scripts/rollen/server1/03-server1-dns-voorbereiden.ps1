# Server1 registreert alleen zijn interne adres in DNS en luistert daar ook op
# Externe namen worden doorgestuurd naar 8.8.8.8.

# nakijken en start

$ErrorActionPreference = 'Stop'

# vaste ip server 1
$serverIP = '192.168.26.10'

# welke dns-records geregistreerd worden
Set-DnsClient -InterfaceAlias 'Ethernet' -RegisterThisConnectionsAddress $false
Set-DnsClient -InterfaceAlias 'Ethernet 2' -RegisterThisConnectionsAddress $true

# forwarder instellen voor namen buiten het domein
Set-DnsServerForwarder -IPAddress '8.8.8.8'

# DNS alleen laten luisteren op de interne kaart
$instellingen = Get-DnsServerSetting -All
$instellingen.ListeningIPAddress = @($serverIP)
Set-DnsServerSetting -InputObject $instellingen

# Internetnamen worden door onze DNS-server doorgestuurd naar de forwarder.
# ::1 is de lokale IPv6-loopback, geen extern DNS-adres.
Set-DnsClientServerAddress -InterfaceAlias 'Ethernet','Ethernet 2' -ServerAddresses $serverIP,'::1'
# Herstart pas nadat alle DNS-instellingen zijn opgeslagen.
Restart-Service DNS
(Get-Service DNS).WaitForStatus('Running', [TimeSpan]::FromMinutes(2))
Clear-DnsClientCache
Write-Host 'DNS op server1 voorbereid.'
