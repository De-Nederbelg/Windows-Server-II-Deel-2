server1 geopend met   
vagrant up server1 --no-provision

ingelogd in server1 met ssh via:  
vagrant ssh server1  
Gebruikersnaam WS26-MVV\Administrator  
Wachtwoord Windows2026!

commando om powershell te openen vanuit cmd: powershell

dit commando uitgevoerd: Install-WindowsFeature FS-iSCSITarget-Server

<!-- naar SConfig-menu gegaan naar powershell (optie 15)
daar dit commando uitgevoerd: Install-WindowsFeature FS-iSCSITarget-Server -->

![rol succesvol geinstalleerd op server1](image.png)

dit uitvoeren:   
New-Item -ItemType Directory -Path C:\iSCSIVirtualDisks -Force  
New-IscsiVirtualDisk -Path C:\iSCSIVirtualDisks\Witness.vhdx -SizeBytes 1GB  
New-IscsiVirtualDisk -Path C:\iSCSIVirtualDisks\SQLData.vhdx -SizeBytes 20GB

New-IscsiServerTarget -TargetName SQLCluster -InitiatorIds 'IPAddress:192.168.26.20','IPAddress:192.168.26.30'  
Add-IscsiVirtualDiskTargetMapping -TargetName SQLCluster -Path C:\iSCSIVirtualDisks\Witness.vhdx  
Add-IscsiVirtualDiskTargetMapping -TargetName SQLCluster -Path C:\iSCSIVirtualDisks\SQLData.vhdx

New-NetFirewallRule -Name WS2-D2-iSCSI -DisplayName 'Deel 2 iSCSI' -Direction Inbound -Action Allow -Protocol TCP -LocalPort 3260 -InterfaceAlias 'Ethernet 2' -RemoteAddress 192.168.26.20,192.168.26.30

Get-IscsiServerTarget | Format-List TargetName, InitiatorIds, LunMappings

---------------

vagrant up server2 --no-provision  
vagrant powershell server2

daarna uitvoeren:  
Install-WindowsFeature Failover-Clustering -IncludeManagementTools

nakijken of tcptestsucceeded true is:  
Test-NetConnection 192.168.26.10 -Port 3260

2 gedeelde schijven verbinden:  
Set-Service MSiSCSI -StartupType Automatic  
Start-Service MSiSCSI

New-IscsiTargetPortal -TargetPortalAddress 192.168.26.10 -InitiatorPortalAddress 192.168.26.20  
$doel = Get-IscsiTarget | Where-Object NodeAddress -like '*sqlcluster*'  
Connect-IscsiTarget -NodeAddress $doel.NodeAddress -TargetPortalAddress 192.168.26.10 -InitiatorPortalAddress 192.168.26.20 -IsPersistent $true

Get-Disk | Where-Object BusType -eq 'iSCSI' | Format-Table Number, @{Name='GrootteGB';Expression={$_.Size / 1GB}}, IsOffline, PartitionStyle

2 schijven zichtbaar van 1 GB en 20 GB (RAW en offline).

-------------------

vagrant up server3 --no-provision

vagrant powershell server3

Install-WindowsFeature Failover-Clustering -IncludeManagementTools

Set-Service MSiSCSI -StartupType Automatic  
Start-Service MSiSCSI -PassThru

New-IscsiTargetPortal -TargetPortalAddress 192.168.26.10 -InitiatorPortalAddress 192.168.26.30  
Connect-IscsiTarget -NodeAddress 'iqn.1991-05.com.microsoft:server1-sqlcluster-target' -TargetPortalAddress 192.168.26.10 -InitiatorPortalAddress 192.168.26.30 -IsPersistent $true  
Get-Disk | Where-Object BusType -eq 'iSCSI' | Format-Table Number, @{Name='GrootteGB';Expression={$_.Size / 1GB}}, IsOffline, PartitionStyle

hier ook beide schijven zichtbaar.

---------------

op server2  
$schijven = @(Get-Disk -Number 1,2 | Where-Object { $_.BusType -eq 'iSCSI' -and $_.PartitionStyle -eq 'RAW' })

$schijven | Format-Table Number, @{Name='GrootteGB';Expression={$_.Size / 1GB}}, BusType, PartitionStyle

Ga verder als je schijf 1 van 1 GB en schijf 2 van 20 GB ziet, allebei iSCSI en RAW.

Set-Disk -InputObject $schijven -IsOffline $false  
Set-Disk -InputObject $schijven -IsReadOnly $false  
Initialize-Disk -Number $schijven.Number -PartitionStyle GPT

Format-Volume -Partition (New-Partition -DiskNumber 1 -UseMaximumSize -ErrorAction Stop) -FileSystem NTFS -NewFileSystemLabel Witness -Confirm:$false  
Format-Volume -Partition (New-Partition -DiskNumber 2 -UseMaximumSize -DriveLetter S -ErrorAction Stop) -FileSystem NTFS -NewFileSystemLabel SQLData -AllocationUnitSize 65536 -Confirm:$false

Get-Volume | Where-Object FileSystemLabel -in 'Witness','SQLData' | Format-Table DriveLetter, FileSystemLabel, FileSystem, HealthStatus

beide Healthy, SQLData op S:

bij het afsluiten een probleem met VirtualBox (E_ACCESSDENIED op server2), host herstart en daarna 4 keer poweroff bij vagrant status.

---------------------

vagrant up client --no-provision

inloggen in gui:   
Gebruikersnaam WS26-MVV\Administrator  
Wachtwoord Windows2026!

We hebben cluadmin.msc nodig maar deze is niet geinstalleerd dus:  
open powershell als administrator:  
Add-WindowsCapability -Online -Name Rsat.FailoverCluster.Management.Tools~~~~0.0.1.0  
time out problemen!! ook error 0x800f0831

dit ook uitgevoerd:  
DISM.exe /Online /Cleanup-Image /RestoreHealth  
sfc /scannow

installeren via gui (Optional features) werkte uiteindelijk wel.

check:  
Get-WindowsCapability -Online -Name Rsat.FailoverCluster.Management.Tools~~~~0.0.1.0 | Select-Object Name, State

State: Installed

naar failover cluster manager:  
Win + R en in run naar: cluadmin.msc

---------------

zorg dat zeker alle vm's actief zijn:  
vagrant up server1 --no-provision  
vagrant up server2 --no-provision  
vagrant up server3 --no-provision  
vagrant up client --no-provision

in client Failover Cluster Manager > Validate Configuration > Next

in select servers or a cluster add names:

server2.WS26-MVV.hogent  
server3.WS26-MVV.hogent

![voorbeeld servers in cluster](image-1.png)

Run all tests (recommended)

opslagtests geslaagd maar Validate IP Configuration faalde: server2 en server3 hadden hetzelfde NAT IP (10.0.2.15) en hetzelfde NAT IPv6-adres. Ook warning voor maar 1 bruikbaar netwerkpad.

------------------

server3 NAT-bereik aangepast in de Vagrantfile:

vb.customize ["modifyvm", :id, "--natnet1", "10.0.3.0/24"]

vagrant reload server3 gaf een time-out bij WinRM omdat 10.0.3.2 niet toegelaten was in de firewall.

tijdelijk teruggezet:  
vb.customize ["modifyvm", :id, "--natnet1", "default"]

host

vagrant up server3 --no-provision  
vagrant powershell server3

Set-NetFirewallRule -Name 'WS2-WinRM-In' -PolicyStore PersistentStore -RemoteAddress '10.0.2.2','10.0.3.2'

check:  
(Get-NetFirewallRule -Name 'WS2-WinRM-In' -PolicyStore ActiveStore | Get-NetFirewallAddressFilter).RemoteAddress

resultaat 10.0.2.2 en 10.0.3.2

exit

terug in de Vagrantfile bij server3:  
vb.customize ["modifyvm", :id, "--natnet1", "10.0.3.0/24"]

host  
vagrant reload server3  
vagrant powershell server3 -c "ipconfig"

server3: NAT 10.0.3.15, gateway 10.0.3.2 en Host-Only 192.168.26.30. NAT IPv6-adres ook gewijzigd.

------------------

op client opnieuw Validate Configuration > server2 en server3 > Run all tests

alle tests geslaagd, enkel warning over 1 bruikbaar netwerkpad tussen de nodes.

------------------

Create Cluster Wizard gaf enkel automatische IP-configuratie aan, daarom via powershell.

eerste poging New-Cluster faalde omdat het Host-Only-netwerk Cluster only was door het ontbreken van een default gateway.

op host nakijken IP van de Host-Only-adapter:  
Get-NetIPConfiguration -All | Where-Object { $_.IPv4Address.IPAddress -like '192.168.26.*' } | Format-Table InterfaceAlias,InterfaceDescription,IPv4Address

resultaat 192.168.26.1

tijdelijke routes toegevoegd (hoge metric zodat NAT voorrang behoudt), op de host:

vagrant powershell server2 -c "New-NetRoute -InterfaceAlias 'Ethernet 2' -DestinationPrefix '0.0.0.0/0' -NextHop '192.168.26.1' -RouteMetric 9000 -PolicyStore ActiveStore -ErrorAction Stop"  
vagrant powershell server3 -c "New-NetRoute -InterfaceAlias 'Ethernet 2' -DestinationPrefix '0.0.0.0/0' -NextHop '192.168.26.1' -RouteMetric 9000 -PolicyStore ActiveStore -ErrorAction Stop"

op client in powershell als administrator:

New-Cluster -Name SQLCL -Node server2,server3 -StaticAddress 192.168.26.50 -IgnoreNetwork '10.0.2.0/24','10.0.3.0/24' -ManagementPointNetworkType Singleton -AdministrativeAccessPoint ActiveDirectoryAndDns

cluster SQLCL succesvol aangemaakt.

------------------

op client Failover Cluster Manager > Connect to Cluster > SQLCL

Networks > properties van het netwerk met subnet 192.168.26.0/24  
naam aangepast naar Intern  
Allow cluster network communication on this network geselecteerd  
Allow clients to connect through this network aangevinkt

tijdelijke routes terug verwijderd vanaf de host:

vagrant powershell server2 -c "Remove-NetRoute -InterfaceAlias 'Ethernet 2' -DestinationPrefix '0.0.0.0/0' -NextHop '192.168.26.1' -PolicyStore ActiveStore -Confirm:`$false"  
vagrant powershell server3 -c "Remove-NetRoute -InterfaceAlias 'Ethernet 2' -DestinationPrefix '0.0.0.0/0' -NextHop '192.168.26.1' -PolicyStore ActiveStore -Confirm:`$false"

SQLCL en IP 192.168.26.50 bleven online.

------------------

extra NAT IP-resources werden automatisch toegevoegd, 10.0.3.15 stond op Failed.

op client Failover Cluster Manager > Cluster Core Resources > Name: SQLCL > Properties > Dependencies

bij Dependencies enkel IP Address: 192.168.26.50 behouden, andere 4 verwijderen via Delete en Apply > OK.

bij Other Resources het nog actieve IPv6-adres via Take Offline offline gezet. Daarna de 4 ontkoppelde IP-resources via Remove verwijderd.

Networks > Properties van Cluster Network 1 en Cluster Network 3 > Do not allow cluster network communication on this network.

uiteindelijke netwerkrollen:  
Cluster Network 1 (10.0.3.0/24): None  
Cluster Network 3 (10.0.2.0/24): None  
Intern (192.168.26.0/24): Cluster and Client

SQLCL en 192.168.26.50 online, server2 en server3 Up.

------------------

op client Failover Cluster Manager > Storage > Disks

Cluster Disk 2 (1 GB) stond online en was automatisch Disk Witness in Quorum. Volume Witness (D:).

Cluster Disk 1 (20 GB) stond online op server3 bij Available Storage.

via Properties hernoemd naar SQLData.

Move Available Storage > Select Node > server2

SQLData online op server2.

------------------

op client:

Resolve-DnsName SQLCL.WS26-MVV.hogent -Type A -Server 192.168.26.10  
Get-ClusterNetwork -Cluster SQLCL | Format-Table Name,Address,Role

DNS geeft 192.168.26.50 terug en netwerkrollen kloppen.

op host checken of SQLData op S: staat:

vagrant powershell server2 -c "Get-Volume -DriveLetter S | Format-Table DriveLetter,FileSystemLabel,HealthStatus"

fout omdat S niet gevonden werd, opgezocht via label:

vagrant powershell server2 -c "Get-Volume -FileSystemLabel 'SQLData' | Format-Table DriveLetter,FileSystemLabel,FileSystem,HealthStatus,Size"

SQLData was Healthy maar stond op E:. Terug aangepast naar S:

vagrant powershell server2 -c "Get-Volume -FileSystemLabel 'SQLData' -ErrorAction Stop | Get-Partition -ErrorAction Stop | Set-Partition -NewDriveLetter S -ErrorAction Stop"

check:

vagrant powershell server2 -c "Get-Volume -DriveLetter S | Format-Table DriveLetter,FileSystemLabel,HealthStatus"

resultaat S: SQLData Healthy.

------------------

Hier gestopt, Windows Failover Cluster klaar. Volgende stap SQL Server 2025 Evaluation installeren als FCI.

keuze FCI: dezelfde SQL-instantie, databank en logins op gedeelde opslag. De SQL-rol kan overgenomen worden door server2 of server3.
