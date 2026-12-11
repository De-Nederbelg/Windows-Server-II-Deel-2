server1 geopend met 
vagrant up server1 --no-provision

ingelogd in server1 met ssh via:
vagrant ssh server1
Gebruikersnaam WS26-MVV\Administrator
Wachtwoord Windows2026!

comando om powershell te openen vanuit cmd: powershell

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

-------------------

vagrant up server3 --no-provision

vagrant powershell server3

Install-WindowsFeature Failover-Clustering -IncludeManagementTools

Set-Service MSiSCSI -StartupType Automatic
Start-Service MSiSCSI -PassThru

New-IscsiTargetPortal -TargetPortalAddress 192.168.26.10 -InitiatorPortalAddress 192.168.26.30
Connect-IscsiTarget -NodeAddress 'iqn.1991-05.com.microsoft:server1-sqlcluster-target' -TargetPortalAddress 192.168.26.10 -InitiatorPortalAddress 192.168.26.30 -IsPersistent $true
Get-Disk | Where-Object BusType -eq 'iSCSI' | Format-Table Number, @{Name='GrootteGB';Expression={$_.Size / 1GB}}, IsOffline, PartitionStyle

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

bij het afsluiten VirtualBox-lock op server2 (E_ACCESSDENIED), host herstart en daarna 4 keer poweroff bij vagrant status.

---------------------

vagrant up client --no-provision

inloggen met in gui: 
Gebruikersnaam WS26-MVV\Administrator
Wachtwoord Windows2026!

We hebben cluadmin.msc nodig maar deze is niet geinstalleerd dus:
open powershell:
Add-WindowsCapability -Online -Name Rsat.FailoverCluster.Management.Tools~~~~0.0.1.0
time out problemen!!
ook error 0x800f0831

dit ook uitgevoerd:
DISM.exe /Online /Cleanup-Image /RestoreHealth
sfc /scannow

als failt doe via gui, bij ons werkte dit uiteindelijk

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

opslagtests geslaagd maar Validate IP Configuration faalde: server2 en server3 hadden hetzelfde NAT IP (10.0.2.15) en hetzelfde NAT IPv6-adres. Ook warning over 1 bruikbaar netwerkpad.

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

------------------

volgende sessie: VM's opgestart met --no-provision (server1 volgende keer eerst opstarten voor AD en iSCSI).

op client Failover Cluster Manager > Connect to Cluster > SQLCL.WS26-MVV.hogent
Nodes beide Up, Witness online. SQLData stond offline, via Bring Online opnieuw online gezet.

op client dsa.msc > OU Gebruikers > New User: svc_sql (First name SQL). User must change password at next logon uitgevinkt. Wachtwoord gekozen zonder SQL in de naam.

op host:
vagrant powershell server2 -c "Get-Volume | Format-Table DriveLetter,FileSystemLabel,DriveType,HealthStatus,SizeRemaining"

S: SQLData Healthy.

voor de ISO beide nodes afgesloten (server1 en client bleven aan):
vagrant halt server3
vagrant halt server2

in VirtualBox bij server2 en server3 Settings > Storage > SATA-controller > Add Optical Drive, dezelfde SQL Server 2025 Evaluation-ISO gekoppeld.

vagrant up server2 --no-provision
vagrant up server3 --no-provision

op server2 had de ISO ook letter D (zelfde als Witness). Daarom dvd-stations op beide nodes naar R: gezet:

vagrant powershell server2 -c "Get-CimInstance Win32_Volume -Filter 'DriveType=5' | Where-Object Label -eq 'SQLServer2025' | Set-CimInstance -Property @{DriveLetter='R:'} -ErrorAction Stop"
vagrant powershell server3 -c "Get-CimInstance Win32_Volume -Filter 'DriveType=5' | Where-Object Label -eq 'SQLServer2025' | Set-CimInstance -Property @{DriveLetter='R:'} -ErrorAction Stop"

check:
vagrant powershell server2 -c "Get-Volume | Format-Table DriveLetter,FileSystemLabel,DriveType"
vagrant powershell server3 -c "Test-Path 'R:\setup.exe'"

server2: R SQLServer2025, D Witness, S SQLData. server3: True.

------------------

op host SQL FCI installatiescript geupload naar server2:

vagrant upload Install-SQLFCI-node1.ps1 C:/Install-SQLFCI-node1.ps1 server2

via VirtualBox console aanmelden op server2 als WS26-MVV\Administrator (ESC > Other user).

Bij het aanmelden problemen met het wachtwoord. Het toetsenbord van het aanmeldscherm stond op US QWERTY (00000409). Via de host aangepast naar Belgische AZERTY:

vagrant powershell server2 -c "Get-ItemProperty 'Registry::HKEY_USERS\.DEFAULT\Keyboard Layout\Preload' | Select-Object '1'"
vagrant powershell server2 -c "Set-ItemProperty -Path 'Registry::HKEY_USERS\.DEFAULT\Keyboard Layout\Preload' -Name '1' -Value '00000813' -ErrorAction Stop"

inloggen gelukt. SConfig optie 15 en whoami: ws26-mvv\administrator

powershell -File C:\Install-SQLFCI-node1.ps1

Eerste poging gestopt door controle in script: S:\ was niet beschikbaar. SQL Setup was nog niet gestart.

op client Failover Cluster Manager > Storage > Disks: SQLData Online, Owner Node server2. Witness Online op server3.

op host check:

vagrant powershell server2 -c "Test-Path 'S:\'"
vagrant powershell server2 -c "Get-CimInstance Win32_Volume | Where-Object Label -eq 'SQLData' | Format-Table DriveLetter,Label,Capacity"

resultaat True, S: SQLData (20 GB). Klaar om het installatiescript opnieuw te starten op server2.

------------------

SQL Setup gestart op server2 met Install-SQLFCI-node1.ps1.
Setup gestopt met exitcode -2068578302 (0x84b40002), The network address is invalid bij controle van netwerknaam SQLFCI.

Microsoft beschrijft deze fout bij de controle via NetServerGetInfo:
https://techcommunity.microsoft.com/blog/sqlserversupport/the-given-network-name-is-unusable-because-there-was-a-failure-trying-to-determi/318661

op host:
vagrant powershell server2 -c "nslookup SQLFCI.WS26-MVV.hogent 192.168.26.10"
vagrant powershell server2 -c "Get-CimInstance Win32_SystemDriver | Where-Object Name -like 'VBox*' | Format-Table Name,State,StartMode"

DNS: Non-existent domain (correct, SQLFCI bestaat nog niet). VBoxSF Running, StartMode System.

op server2:
net view \\SQLFCI

System error 53 (correct).

via de host testscript geupload:
vagrant upload Test-SQLFCIName.ps1 C:/Test-SQLFCIName.ps1 server2

op server2 als domeinbeheerder:
powershell -File C:\Test-SQLFCIName.ps1

NetServerGetInfo: SQLFCI gaf 53, maar \\SQLFCI gaf 1707. ProviderOrder begon met VBoxSF. SQL Setup had de juiste naam SQLFCI en het juiste IP 192.168.26.51 op Intern.

op server2 alleen Shared Folders-driver gestopt:
sc.exe stop VBoxSF

resultaat: STOPPED, exitcode 0.

powershell -File C:\Test-SQLFCIName.ps1

nu alle naamcontroles 53, ook \\SQLFCI. De oorzaak was dus VBoxSF. De gedeelde map is tijdelijk niet bereikbaar, maar het installatiescript staat op C: en de ISO op R:. Geen herstart, Guest Additions niet verwijderd en Vagrantfile niet aangepast.

Laat VBoxSF gestopt tijdens de volgende SQL Setup-poging. StartMode is niet gewijzigd.

------------------

op server2 opnieuw SQL Setup gestart terwijl VBoxSF gestopt was:
powershell -File C:\Install-SQLFCI-node1.ps1

Setup result: 0 (geslaagd).

op client Failover Cluster Manager > Roles: SQL Server (MSSQLSERVER) Running op server2.

Eerste SQL FCI-node klaar. SQL Server-naam SQLFCI, IP 192.168.26.51. Nog geen SQL-failover naar server3 tot AddNode uitgevoerd is.

Volgende stap: controleren of VBoxSF terug draait op server2 en AddNode uitvoeren op server3.

------------------

server3 toevoegen aan bestaande SQL-instantie via AddNode.

op host:
vagrant upload Install-SQLFCI-node2.ps1 C:/Install-SQLFCI-node2.ps1 server3

op server3 ingelogd als domeinbeheerder, SConfig optie 15:
powershell -File C:\Install-SQLFCI-node2.ps1

wachtwoord van svc_sql ingevuld (zelfde serviceaccount als server2). SQLData bleef op server2. Setup result: 0, SQL Setup exitcode: 0.

op client Failover Cluster Manager > Roles > SQL Server (MSSQLSERVER) > Move > Select Node > server3.
Resultaat: Running op server3. SQL-rol daarna terug actief op server2.

------------------

2.2 afwerken met SSMS op client.

op client:
Resolve-DnsName SQLFCI.WS26-MVV.hogent -Type A
Test-NetConnection SQLFCI.WS26-MVV.hogent -Port 1433

DNS correct: 192.168.26.51. Ping True, TCP False.

op host:
vagrant powershell server2 -c "Get-NetTCPConnection -State Listen -LocalPort 1433 -ErrorAction SilentlyContinue | Format-Table LocalAddress,LocalPort"
vagrant powershell server3 -c "Get-NetTCPConnection -State Listen -LocalPort 1433 -ErrorAction SilentlyContinue | Format-Table LocalAddress,LocalPort"

server2 luistert op 192.168.26.51:1433, server3 niet (passieve node).

firewallregels toegevoegd op beide nodes, enkel SQL virtueel IP en intern netwerk:
vagrant powershell server2 -c "New-NetFirewallRule -Name 'WS2-D2-SQL' -DisplayName 'Deel 2 SQL Server' -Group WS2 -Direction Inbound -Action Allow -Protocol TCP -LocalPort 1433 -LocalAddress 192.168.26.51 -RemoteAddress 192.168.26.0/24 -InterfaceAlias 'Ethernet 2'"
vagrant powershell server3 -c "New-NetFirewallRule -Name 'WS2-D2-SQL' -DisplayName 'Deel 2 SQL Server' -Group WS2 -Direction Inbound -Action Allow -Protocol TCP -LocalPort 1433 -LocalAddress 192.168.26.51 -RemoteAddress 192.168.26.0/24 -InterfaceAlias 'Ethernet 2'"

beide regels Enabled, Action Allow, PersistentStore.

host gebruikt niet de DNS van het domein, dus test uitgevoerd vanuit client:
vagrant powershell client -c "Test-NetConnection SQLFCI.WS26-MVV.hogent -Port 1433"

TcpTestSucceeded True, RemoteAddress 192.168.26.51, SourceAddress 192.168.26.101.

SSMS nog te installeren en beide authenticatiemethoden testen. Client heeft momenteel 2 GB RAM; voorlopig geen resourcewijziging.

------------------

SSMS installeren op client (2 GB RAM behouden).

via browser op client gedownload:
https://aka.ms/ssms/22/release/vs_SSMS.exe

vs_SSMS.exe geopend > Visual Studio Installer. Hybrid and Migration uitgevinkt, geen optionele workloads. Alleen SSMS Core Components, Install while downloading > Install.

SQL Server Management Studio 22 (22.13.0) succesvol geinstalleerd. Launch.

verbinding:
Server name: SQLFCI.WS26-MVV.hogent
Authentication: Windows Authentication (WS26-MVV\Administrator)
Encryption: Mandatory

eerste verbinding gaf certificaatwaarschuwing (certificate chain was issued by an authority that is not trusted). Trust server certificate aangevinkt op deze labo-verbinding; geen serverinstellingen gewijzigd. Verbinding gelukt.

New Query:
SELECT SERVERPROPERTY('MachineName') AS Clusternaam,
       SERVERPROPERTY('ComputerNamePhysicalNetBIOS') AS ActieveNode,
       ORIGINAL_LOGIN() AS IngelogdAls;

resultaat: SQLFCI | SERVER2 | WS26-MVV\Administrator

ook verbinding via SQL Server Authentication, login sa en Trust server certificate aangevinkt. Dezelfde query op sa-verbinding:
SQLFCI | SERVER2 | sa

op client Failover Cluster Manager > Roles > SQL Server (MSSQLSERVER) > Move > Select Node > server3.

terug in SSMS beide queries opnieuw uitgevoerd:
SQLFCI | SERVER3 | WS26-MVV\Administrator
SQLFCI | SERVER3 | sa

Beide authenticatiemethoden werken op beide nodes via dezelfde SQL-clusternaam. Geplande failover geslaagd.

2.2 volledig afgerond (11/12/2026).

Voor afsluiten nog controleren of VBoxSF op server2 terug draait (sc.exe query VBoxSF; indien STOPPED: sc.exe start VBoxSF).

Volgende sessie: 2.3 (webapplicatie, databank en app-login, IIS HTTPS met certificaat van de CA), daarna volledige uitvaltests en demo volgens checklist.

------------------

Controle voor afsluiten (11/12/2026):
vagrant powershell server2 -c "sc.exe query VBoxSF"
STATE: 4 RUNNING, beide exit codes 0. VBoxSF draait dus opnieuw; de tijdelijke stop voor de eerste SQL-installatie is opgeheven. Geen wijziging aan de startup mode of Vagrantfile nodig.

2.2 is klaar. Laatste SSMS-tests tonen SQLFCI op SERVER3, server2 is de passieve node.

Afsluitvolgorde (nog uit te voeren):
SSMS en Failover Cluster Manager sluiten op de client. Op de host steeds een commando tegelijk en wachten tot de VM volledig is afgesloten:
vagrant halt client
vagrant halt server2
vagrant halt server3
vagrant halt server1
vagrant status

Geen --force gebruiken. Bij fouten stoppen en controleren, niet verder afsluiten zolang de voorgaande VM nog draait. Server1 (AD, DNS en iSCSI target) als laatste zodat de cluster zijn gedeelde schijven nog kan gebruiken tijdens het afsluiten. Alle vier moeten poweroff zijn.

Volgende sessie op host in de scripts-map, steeds wachten tot de vorige VM ready is:
vagrant up server1 --no-provision
vagrant up server3 --no-provision
vagrant up server2 --no-provision
vagrant up client --no-provision

Server1 eerst klaar laten komen. Daarna op de client Failover Cluster Manager controleren (beide nodes Up, SQL Server-rol Running, Witness en SQLData Online) en SSMS opnieuw verbinden met SQLFCI.WS26-MVV.hogent. Dan verder met 2.3. Geen bestaande snapshots terugzetten of provisioning opnieuw uitvoeren.

Afsluiting bevestigd (11/12/2026): client, server2, server3 en server1 in de voorgestelde volgorde afgesloten. Bij de drie servers werd Attempting graceful shutdown of VM... getoond, geen foutmeldingen of geforceerde afsluiting in de output.

vagrant status:
server1    poweroff (virtualbox)
server2    poweroff (virtualbox)
server3    poweroff (virtualbox)
client     poweroff (virtualbox)

Alle VM's zijn uit. 2.2 afgerond, volgende sessie starten volgens bovenstaande volgorde en verder met 2.3.
