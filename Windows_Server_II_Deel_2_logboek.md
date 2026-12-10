# Windows Server II - Deel 2

Matthew van Vught | Klasgroep 3B2 | Academiejaar 2026-2027

## Voorbereiding

De 4 VM's van Deel 1 waren al uitgerold en hebben een snapshot van na de installatie. De VM's gebruiken elk 2 GB RAM.

De Vagrant-commando's worden op de fysieke host uitgevoerd in de `scripts`-map met de Vagrantfile. De andere commando's staan telkens bij de VM waarop ze uitgevoerd zijn.

Voor het SQL-cluster hebben we gekozen voor een Failover Cluster Instance (FCI). Server2 en server3 gebruiken hierbij dezelfde gedeelde opslag. Bij uitval van een node wordt de SQL-instantie overgenomen door de andere node, met dezelfde databank en logins.

Hieronder staan de uitgevoerde stappen tot aan de installatie van SQL Server.

---

## Server1: gedeelde opslag aanmaken

server1 geopend vanaf de host:

```powershell
vagrant up server1 --no-provision
vagrant ssh server1
```

Ingelogd op server1:

- Gebruikersnaam: `WS26-MVV\Administrator`
- Wachtwoord: zoals ingesteld in Deel 1

Commando om PowerShell te openen vanuit cmd:

```powershell
powershell
```

Rol voor iSCSI installeren:

```powershell
Install-WindowsFeature FS-iSCSITarget-Server
```

De rol was de eerste keer via SConfig (optie 15 naar PowerShell) geïnstalleerd. Bij het opnieuw uitvoeren via SSH kregen we `NoChangeNeeded`.

![rol succesvol geinstalleerd op server1](image.png)

Gedeelde schijven aanmaken:

```powershell
New-Item -ItemType Directory -Path C:\iSCSIVirtualDisks -Force
New-IscsiVirtualDisk -Path C:\iSCSIVirtualDisks\Witness.vhdx -SizeBytes 1GB
New-IscsiVirtualDisk -Path C:\iSCSIVirtualDisks\SQLData.vhdx -SizeBytes 20GB
```

iSCSI-target aanmaken voor server2 en server3 en de 2 gedeelde schijven eraan koppelen:

```powershell
New-IscsiServerTarget -TargetName SQLCluster -InitiatorIds 'IPAddress:192.168.26.20','IPAddress:192.168.26.30'
Add-IscsiVirtualDiskTargetMapping -TargetName SQLCluster -Path C:\iSCSIVirtualDisks\Witness.vhdx
Add-IscsiVirtualDiskTargetMapping -TargetName SQLCluster -Path C:\iSCSIVirtualDisks\SQLData.vhdx
```

Firewallregel op server1 aangemaakt voor iSCSI (TCP 3260):

```powershell
New-NetFirewallRule -Name WS2-D2-iSCSI -DisplayName 'Deel 2 iSCSI' -Direction Inbound -Action Allow -Protocol TCP -LocalPort 3260 -InterfaceAlias 'Ethernet 2' -RemoteAddress 192.168.26.20,192.168.26.30
```

Target en gekoppelde schijven controleren:

```powershell
Get-IscsiServerTarget | Format-List TargetName, InitiatorIds, LunMappings
```

---

## Server2: gedeelde schijven verbinden

Op de host:

```powershell
vagrant up server2 --no-provision
vagrant powershell server2
```

Op server2:

```powershell
Install-WindowsFeature Failover-Clustering -IncludeManagementTools
```

Nakijken of TCP 3260 op server1 bereikbaar is:

```powershell
Test-NetConnection 192.168.26.10 -Port 3260
```

`TcpTestSucceeded` was `True`.

De iSCSI-service automatisch laten opstarten en starten:

```powershell
Set-Service MSiSCSI -StartupType Automatic
Start-Service MSiSCSI
```

De 2 gedeelde schijven verbinden:

```powershell
New-IscsiTargetPortal -TargetPortalAddress 192.168.26.10 -InitiatorPortalAddress 192.168.26.20
$doel = Get-IscsiTarget | Where-Object NodeAddress -like '*sqlcluster*'
Connect-IscsiTarget -NodeAddress $doel.NodeAddress -TargetPortalAddress 192.168.26.10 -InitiatorPortalAddress 192.168.26.20 -IsPersistent $true
```

Nakijken of de 2 schijven zichtbaar zijn:

```powershell
Get-Disk | Where-Object BusType -eq 'iSCSI' | Format-Table Number, @{Name='GrootteGB';Expression={$_.Size / 1GB}}, IsOffline, PartitionStyle
```

Beide schijven werden gevonden (1 GB en 20 GB). Ze stonden offline en hadden partition style RAW.

---

## Server3: gedeelde schijven verbinden

Op de host:

```powershell
vagrant up server3 --no-provision
vagrant powershell server3
```

Op server3:

```powershell
Install-WindowsFeature Failover-Clustering -IncludeManagementTools

Set-Service MSiSCSI -StartupType Automatic
Start-Service MSiSCSI -PassThru
```

De iSCSI-service gaf eerst een waarschuwing bij het opstarten, maar de uiteindelijke status was Running.

Gedeelde schijven verbinden met het interne IP van server3:

```powershell
New-IscsiTargetPortal -TargetPortalAddress 192.168.26.10 -InitiatorPortalAddress 192.168.26.30
Connect-IscsiTarget -NodeAddress 'iqn.1991-05.com.microsoft:server1-sqlcluster-target' -TargetPortalAddress 192.168.26.10 -InitiatorPortalAddress 192.168.26.30 -IsPersistent $true
```

Nakijken of hier ook beide schijven zichtbaar zijn:

```powershell
Get-Disk | Where-Object BusType -eq 'iSCSI' | Format-Table Number, @{Name='GrootteGB';Expression={$_.Size / 1GB}}, IsOffline, PartitionStyle
```

Op server3 waren beide schijven ook zichtbaar (1 GB en 20 GB, offline en RAW).

---

## Server2: gedeelde schijven formatteren

Dit is enkel op server2 uitgevoerd omdat beide nodes dezelfde gedeelde schijven gebruiken.

Op server2 gecontroleerd welke nieuwe schijven geformatteerd moesten worden:

```powershell
$schijven = @(Get-Disk -Number 1,2 | Where-Object { $_.BusType -eq 'iSCSI' -and $_.PartitionStyle -eq 'RAW' })

$schijven | Format-Table Number, @{Name='GrootteGB';Expression={$_.Size / 1GB}}, BusType, PartitionStyle
```

Schijf 1 was 1 GB en schijf 2 was 20 GB. Beide iSCSI en RAW.

Schijven online en schrijfbaar zetten, daarna initialiseren als GPT:

```powershell
Set-Disk -InputObject $schijven -IsOffline $false
Set-Disk -InputObject $schijven -IsReadOnly $false
Initialize-Disk -Number $schijven.Number -PartitionStyle GPT
```

Schijf 1 formatteren als Witness en schijf 2 als SQLData (S:):

```powershell
Format-Volume -Partition (New-Partition -DiskNumber 1 -UseMaximumSize -ErrorAction Stop) -FileSystem NTFS -NewFileSystemLabel Witness -Confirm:$false
Format-Volume -Partition (New-Partition -DiskNumber 2 -UseMaximumSize -DriveLetter S -ErrorAction Stop) -FileSystem NTFS -NewFileSystemLabel SQLData -AllocationUnitSize 65536 -Confirm:$false
```

Nakijken:

```powershell
Get-Volume | Where-Object FileSystemLabel -in 'Witness','SQLData' | Format-Table DriveLetter, FileSystemLabel, FileSystem, HealthStatus
```

Beide volumes waren NTFS en Healthy. SQLData had stationsletter S.

Bij het afsluiten van de VM's hadden we nog even een probleem met de vergrendeling van server2 in VirtualBox (VBoxManage E_ACCESSDENIED). De host opnieuw opgestart en met `vagrant status` nagekeken. Daarna stonden alle 4 de VM's op poweroff.

---

## Client: Failover Cluster Manager installeren

Op de host:

```powershell
vagrant up client --no-provision
```

Inloggen in de GUI van de client:

- Gebruikersnaam: `WS26-MVV\Administrator`
- Wachtwoord: zoals ingesteld in Deel 1

We hebben `cluadmin.msc` nodig, maar deze was nog niet geïnstalleerd.

PowerShell openen als administrator op client:

```powershell
Add-WindowsCapability -Online -Name Rsat.FailoverCluster.Management.Tools~~~~0.0.1.0
```

Problemen met time-outs en foutcode 0x800f0831. Daarvoor ook deze commando's uitgevoerd:

```powershell
DISM.exe /Online /Cleanup-Image /RestoreHealth
sfc /scannow
```

DISM is succesvol afgerond en sfc vond geen integriteitsproblemen. Installatie van de Failover Cluster Management Tools via de GUI van Optional features ging uiteindelijk wel vlot.

Nakijken of de installatie gelukt is:

```powershell
Get-WindowsCapability -Online -Name Rsat.FailoverCluster.Management.Tools~~~~0.0.1.0 | Select-Object Name, State
```

Resultaat: Installed.

Failover Cluster Manager openen via Win + R:

```text
cluadmin.msc
```

---

## Eerste clustervalidatie

Zorg dat de 4 VM's actief zijn. Op de host:

```powershell
vagrant up server1 --no-provision
vagrant up server2 --no-provision
vagrant up server3 --no-provision
vagrant up client --no-provision
vagrant status
```

Op client:

Failover Cluster Manager > Validate Configuration > Next

Bij Select Servers or a Cluster volgende namen toevoegen:

- server2.WS26-MVV.hogent
- server3.WS26-MVV.hogent

![voorbeeld servers in cluster](image-1.png)

Run all tests (recommended)

Resultaat van de eerste validatie:

- De 2 gedeelde schijven slaagden voor de opslagtests, waaronder Disk Failover en SCSI-3 Persistent Reservation.
- Validate IP Configuration faalde omdat server2 en server3 hetzelfde NAT IPv4-adres (10.0.2.15) en hetzelfde NAT IPv6-adres hadden.
- Waarschuwing omdat er maar één bruikbaar netwerkpad was tussen beide nodes.

---

## NAT-probleem oplossen op server3

We hebben in de Vagrantfile bij het VirtualBox-providerblok van server3 een ander NAT-bereik ingesteld:

```ruby
vb.customize ["modifyvm", :id, "--natnet1", "10.0.3.0/24"]
```

Bij `vagrant reload server3` kregen we een time-out bij WinRM omdat de bestaande firewallregel nog enkel 10.0.2.2 toeliet.

Om opnieuw toegang te krijgen het NAT-bereik tijdelijk teruggezet naar default:

```ruby
vb.customize ["modifyvm", :id, "--natnet1", "default"]
```

Op de host:

```powershell
vagrant up server3 --no-provision
vagrant powershell server3
```

Op server3 de bestaande WinRM-firewallregel aangepast zodat beide NAT-gateways toegelaten zijn:

```powershell
Set-NetFirewallRule -Name 'WS2-WinRM-In' -PolicyStore PersistentStore -RemoteAddress '10.0.2.2','10.0.3.2'
```

Check:

```powershell
(Get-NetFirewallRule -Name 'WS2-WinRM-In' -PolicyStore ActiveStore | Get-NetFirewallAddressFilter).RemoteAddress
```

Resultaat: 10.0.2.2 en 10.0.3.2.

Met `exit` terug naar PowerShell op de host. In de Vagrantfile bij server3 opnieuw het nieuwe NAT-bereik ingesteld:

```ruby
vb.customize ["modifyvm", :id, "--natnet1", "10.0.3.0/24"]
```

Op de host:

```powershell
vagrant reload server3
vagrant powershell server3 -c "ipconfig"
```

Resultaat server3:

- Ethernet (NAT): 10.0.3.15, subnet /24 en gateway 10.0.3.2.
- Ethernet 2 (Host-Only): 192.168.26.30, subnet /24.
- Het NAT IPv6-adres was ook gewijzigd.

WinRM werkte opnieuw en de Host-Only-adressen van server2 en server3 zijn 192.168.26.20 en 192.168.26.30.

---

## Tweede clustervalidatie

Op client opnieuw via Failover Cluster Manager:

Validate Configuration > server2 en server3 > Run all tests

De tweede validatie slaagde. Validate IP Configuration was succesvol en ook de opslagtests slaagden opnieuw.

Er bleef nog een waarschuwing over het enkele bruikbare netwerkpad tussen beide nodes. Dit is het Host-Only-netwerk van onze opstelling.

---

## Windows Failover Cluster aanmaken

Naam gekozen voor het Windows-cluster: SQLCL.

IP-adres gekozen: 192.168.26.50 (buiten de DHCP-scope).

De Create Cluster Wizard gaf enkel automatische IP-configuratie aan, daarom hebben we PowerShell gebruikt.

De eerste poging om het cluster aan te maken gaf de fout `no appropriate ClusterandClient network was found`. Het Host-Only-netwerk had geen default gateway en werd als Cluster only beschouwd.

Op de host nagekeken wat het IP-adres van de VirtualBox Host-Only-adapter is:

```powershell
Get-NetIPConfiguration -All | Where-Object { $_.IPv4Address.IPAddress -like '192.168.26.*' } | Format-Table InterfaceAlias,InterfaceDescription,IPv4Address
```

Resultaat: 192.168.26.1.

Daarna tijdelijk een default route met hoge metric toegevoegd op server2 en server3. Dit was een oplossing voor het probleem bij het aanmaken van het cluster.

Op de host (één commando per keer):

```powershell
vagrant powershell server2 -c "New-NetRoute -InterfaceAlias 'Ethernet 2' -DestinationPrefix '0.0.0.0/0' -NextHop '192.168.26.1' -RouteMetric 9000 -PolicyStore ActiveStore -ErrorAction Stop"
```

```powershell
vagrant powershell server3 -c "New-NetRoute -InterfaceAlias 'Ethernet 2' -DestinationPrefix '0.0.0.0/0' -NextHop '192.168.26.1' -RouteMetric 9000 -PolicyStore ActiveStore -ErrorAction Stop"
```

Beide opdrachten slaagden. Door de hoge metric behield de NAT-route voorrang.

Op client in PowerShell als administrator opnieuw het cluster aangemaakt:

```powershell
New-Cluster -Name SQLCL -Node server2,server3 -StaticAddress 192.168.26.50 -IgnoreNetwork '10.0.2.0/24','10.0.3.0/24' -ManagementPointNetworkType Singleton -AdministrativeAccessPoint ActiveDirectoryAndDns
```

Deze keer slaagde het commando en kregen we de naam SQLCL terug.

---

## Clusternetwerk instellen

Op client in Failover Cluster Manager verbonden met SQLCL.

Onder Networks:

- Properties van het netwerk met subnet 192.168.26.0/24 geopend.
- Naam aangepast naar Intern.
- Allow cluster network communication on this network geselecteerd.
- Allow clients to connect through this network aangevinkt.

Daarna de 2 tijdelijke routes opnieuw verwijderd op de host:

```powershell
vagrant powershell server2 -c "Remove-NetRoute -InterfaceAlias 'Ethernet 2' -DestinationPrefix '0.0.0.0/0' -NextHop '192.168.26.1' -PolicyStore ActiveStore -Confirm:`$false"
```

```powershell
vagrant powershell server3 -c "Remove-NetRoute -InterfaceAlias 'Ethernet 2' -DestinationPrefix '0.0.0.0/0' -NextHop '192.168.26.1' -PolicyStore ActiveStore -Confirm:`$false"
```

Beide opdrachten slaagden. SQLCL en IP 192.168.26.50 bleven online.

---

## Extra IP-resources verwijderen uit het cluster

Windows had bij het aanmaken ook IP-resources van de NAT-netwerken toegevoegd. 10.0.3.15 stond hierdoor als Failed bij de Cluster Core Resources.

Op client in Failover Cluster Manager:

- Cluster Core Resources > Name: SQLCL > Properties > Dependencies.
- Bij Dependencies alleen IP Address: 192.168.26.50 behouden.
- De andere 4 afhankelijkheden via Delete verwijderd en Apply > OK.
- De losgekoppelde IP-resources stonden daarna bij Other Resources.
- Het IPv6-adres dat nog online stond via Take Offline offline gezet.
- De 4 IP-resources bij Other Resources via Remove verwijderd (10.0.3.15, Address on Cluster Network 3 en de 2 fd17 IPv6-adressen).

Daarna onder Networks bij de 2 NAT-netwerken Properties geopend en Do not allow cluster network communication on this network geselecteerd.

Uiteindelijke netwerkrollen:

| Naam | Subnet | Cluster Use |
| --- | --- | --- |
| Cluster Network 1 | 10.0.3.0/24 | None |
| Cluster Network 3 | 10.0.2.0/24 | None |
| Intern | 192.168.26.0/24 | Cluster and Client |

SQLCL en 192.168.26.50 stonden nog steeds online. Onder Nodes gecontroleerd dat server2 en server3 beide Up waren.

---

## Gedeelde opslag en quorum nakijken

Op client in Failover Cluster Manager > Storage > Disks:

- Cluster Disk 2 (1 GB) stond automatisch ingesteld als Disk Witness in Quorum. Het volume was Witness (D:).
- Cluster Disk 1 (20 GB) stond bij Available Storage op server3.

Cluster Disk 1 via Properties hernoemd naar SQLData.

Omdat we eerst SQL Server gaan installeren op server2, de beschikbare opslag verplaatst via Move Available Storage > Select Node > server2.

Resultaat:

| Naam | Status | Assigned To | Owner Node | Capaciteit |
| --- | --- | --- | --- | --- |
| Cluster Disk 2 | Online | Disk Witness in Quorum | server2 | 1 GB |
| SQLData | Online | Available Storage | server2 | 20 GB |

---

## Laatste controles

Op client in PowerShell:

```powershell
Resolve-DnsName SQLCL.WS26-MVV.hogent -Type A -Server 192.168.26.10
Get-ClusterNetwork -Cluster SQLCL | Format-Table Name,Address,Role
```

DNS gaf 192.168.26.50 terug en de netwerkrollen klopten.

Op de host gekeken of stationsletter S beschikbaar was op server2:

```powershell
vagrant powershell server2 -c "Get-Volume -DriveLetter S | Format-Table DriveLetter,FileSystemLabel,HealthStatus"
```

Hierbij kregen we een fout omdat S niet gevonden werd. Het bestaande volume opgezocht via het label:

```powershell
vagrant powershell server2 -c "Get-Volume -FileSystemLabel 'SQLData' | Format-Table DriveLetter,FileSystemLabel,FileSystem,HealthStatus,Size"
```

Resultaat: SQLData, NTFS, Healthy, ongeveer 20 GB, maar met stationsletter E.

Stationsletter terug aangepast naar S:

```powershell
vagrant powershell server2 -c "Get-Volume -FileSystemLabel 'SQLData' -ErrorAction Stop | Get-Partition -ErrorAction Stop | Set-Partition -NewDriveLetter S -ErrorAction Stop"
```

Opnieuw gecontroleerd:

```powershell
vagrant powershell server2 -c "Get-Volume -DriveLetter S | Format-Table DriveLetter,FileSystemLabel,HealthStatus"
```

Resultaat:

```text
DriveLetter FileSystemLabel HealthStatus
----------- --------------- ------------
S           SQLData         Healthy
```

**Hier zijn we gestopt.**

- SQLCL op 192.168.26.50 werkt.
- Server2 en server3 staan Up.
- De Witness van 1 GB en SQLData van 20 GB staan online.
- SQLData staat op server2 met stationsletter S en is Healthy.

Volgende stap is de installatie van SQL Server 2025 Evaluation als FCI.

---

## Gebruikte bronnen

- Opdracht Windows Server II 2026-2027 en Checklist Demo (Deel 2).
- [Microsoft Learn - WSFC met SQL Server (FCI en gedeelde opslag)](https://learn.microsoft.com/en-us/sql/sql-server/failover-clusters/windows/windows-server-failover-clustering-wsfc-with-sql-server)
- [Microsoft Learn - iSCSI Target Server](https://learn.microsoft.com/en-us/windows-server/storage/iscsi/iscsi-target-server)
- [Microsoft Learn - Create a failover cluster](https://learn.microsoft.com/en-us/windows-server/failover-clustering/create-failover-cluster)
- [Microsoft Learn - New-Cluster](https://learn.microsoft.com/en-us/powershell/module/failoverclusters/new-cluster?view=windowsserver2025-ps)
- [Oracle VirtualBox - NAT-instellingen](https://docs.oracle.com/en/virtualization/virtualbox/7.2/user/AdvancedTopics.html)
- [Microsoft Learn - New-NetRoute](https://learn.microsoft.com/en-us/powershell/module/nettcpip/new-netroute?view=windowsserver2025-ps)
- [Microsoft Learn - Remove-ClusterResource](https://learn.microsoft.com/en-us/powershell/module/failoverclusters/remove-clusterresource?view=windowsserver2025-ps)
- [Microsoft Learn - Set-Partition](https://learn.microsoft.com/en-us/powershell/module/storage/set-partition?view=windowsserver2025-ps)
