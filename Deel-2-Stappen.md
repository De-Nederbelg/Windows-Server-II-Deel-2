server1 geopend met 
vagrant up server1 --no-provision

ingelogd in server1 met ssh via:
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

---------------------

vagrant up client --no-provision

inloggen met in gui: 
Gebruikersnaam WS26-MVV\Administrator
Wachtwoord Windows2026!

We hebben cluadmin.msc nodig maar deze is niet geinstalleerd dus:
open powershell:
Add-WindowsCapability -Online -Name Rsat.FailoverCluster.Management.Tools~~~~0.0.1.0
time out problemen!!

als failt doe via gui aangezien die ook delen kan downloaden en niet helemaal opnieuw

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

------------------

host

vagrant powershell server3

Set-NetFirewallRule -Name 'WS2-WinRM-In' -PolicyStore PersistentStore -RemoteAddress '10.0.2.2','10.0.3.2'

check:
(Get-NetFirewallRule -Name 'WS2-WinRM-In' -PolicyStore ActiveStore | Get-NetFirewallAddressFilter).RemoteAddress
