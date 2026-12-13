# Demo Windows Server II – Deel 2

## Klaarzetten vóór de opname

**Host.** Open PowerShell. Start alleen VM's die nog uitstaan en wacht telkens tot de vorige klaar is.

```powershell
Set-Location 'D:\Hogent-Applied-information-technology\Windows-Server-II-Opdracht-Deel-2\scripts'
vagrant status
vagrant up server1 --no-provision
vagrant up server2 --no-provision
vagrant up server3 --no-provision
vagrant up client --no-provision
```

Laat VirtualBox Manager en PowerShell open. Laat server1 en de client tijdens de tests aan.

**Client.** Meld je aan als `WS26-MVV\Administrator`. Zet deze vensters vooraf klaar (Win + R).

- `cluadmin.msc` → **Connect to Cluster** → `SQLCL.WS26-MVV.hogent`. Controleer **Nodes** (beide Up) en **Storage → Disks** (beide Online). Zet indien nodig bij **Roles → SQL Server (MSSQLSERVER) → Move → Select Node** de SQL-rol op server2. Controleer bij de SQL-rol **Properties → Failover** of **Prevent failback** aanstaat.
- Windows PowerShell als administrator → test `Get-ClusterQuorum -Cluster SQLCL` en zet het commando klaar.
- `dnsmgmt.msc` → verbind met server1 → **Forward Lookup Zones → WS26-MVV.hogent**. Zet de A-records SQLCL (.50) en SQLFCI (.51) in beeld.
- `dhcpmgmt.msc` → server3 → **IPv4 → Scope → Address Pool** (.100–.200).
- `certsrv.msc` → rechtsklik **Certification Authority (Local) → Retarget Certification Authority → Another computer** → `server3.WS26-MVV.hogent` → **WS26-MVV-CA → Issued Certificates** → aanvraag 3.
- Edge → https://intranet.WS26-MVV.hogent. Meld je aan met `demo@ws26-mvv.hogent`.

**SSMS op de client.** Maak drie verbindingen met `SQLFCI.WS26-MVV.hogent`.

| Authenticatie | Login |
| --- | --- |
| Windows Authentication | `WS26-MVV\Administrator` |
| SQL Server Authentication | `sa` |
| SQL Server Authentication | `hogent` |

Gebruik bij deze labo-SQL-verbindingen de bestaande instelling **Trust server certificate** (SSMS). Rechtsklik in Object Explorer per verbinding → **New Query**. Kies bovenaan `hogent_db` en zet in elk tabblad dezelfde query klaar.

```sql
SELECT SERVERPROPERTY('ComputerNamePhysicalNetBIOS') AS ActieveNode;
```

Test F5 in alle drie tabs (SERVER2). Hou de login, databank en resultaten leesbaar. Klap **Databases → hogent_db → Tables** open. Verbind na een uitval zo nodig opnieuw via **Query → Connection → Change Connection** met dezelfde servernaam en login. Rechtsklik op Databases → Refresh om de lijst te vernieuwen.

**Panopto.** Neem in Panopto het scherm op waarop je de host en client toont, met microfoon en webcam. Hou wachtwoorden uit beeld. Lees het draaiboek op je gsm of tweede scherm. Pauzeer alleen tijdens het wachten op opstarten, afsluiten of de overname. Hervat vóór je het resultaat toont. Oefen één keer met de timer. Richttijd **5:40**, maximaal **6:00**.

## Opname – volgorde van de Excel-checklist

### 1. Introductie (0:00)

*Toon de vier VM's in VirtualBox Manager en leg je opstelling uit.*

> Dit is de demo van Matthew van Vught voor deel 2. Vanop de client surf ik naar mijn IIS-website op server 1. Die verbindt via SQLFCI met server 2 of 3.

*Keuze voor FCI en waarom.*

> Ik heb gekozen voor FCI omdat server 2 en server 3 dezelfde gedeelde opslag gebruiken voor hun databank. Bij een Always On Availability Group zou iedere server een aparte kopie van de databank hebben.

*Installatie en configuratie van het SQL-cluster.*

> Op server 1 heb ik de gedeelde iSCSI-opslag gemaakt. Daarna installeerde ik Failover Clustering op beide nodes en maakte ik SQLCL aan. Met de ISO van SQL Server 2025 Evaluation installeerde ik via PowerShell de FCI op server 2. Server 3 voegde ik toe via AddNode.

### 2. Quorum/witness (0:43)

*Ga naar PowerShell op de client.*

> Voor quorum heb ik een meerderheid van de stemmen nodig. Beide nodes hebben een stem en de witness ook. Valt één node uit, dan hebben we met de witness nog twee van de drie stemmen.

*Voer uit en wijs bij de uitvoer de witness Cluster Disk 2 aan.*

```powershell
Get-ClusterQuorum -Cluster SQLCL
```

> Hier zie je dat Cluster Disk 2 mijn witness is.

### 3. Windows Failover Cluster (1:05)

*Open Failover Cluster Manager op de client → Nodes.*

> Hier op de client staan beide nodes op Up.

*DNS Manager → wijs SQLCL (192.168.26.50) en SQLFCI (192.168.26.51) aan. DHCP → Address Pool (192.168.26.100–192.168.26.200).*

> Hier zie je de vaste IP-adressen van SQLCL en SQLFCI. Die liggen allebei buiten mijn DHCP-scope.

*Terug in Failover Cluster Manager → Storage → Disks. Toon Cluster Disk 2 (Disk Witness in Quorum, 1 GB) en SQLData (20 GB). Ga naar Roles → SQL Server (MSSQLSERVER) (Running, Owner Node server2).*

> De schijven zijn Online en SQL draait op server 2.

### 4. SQL Server (1:41)

*In SSMS → Connect. Maak verbinding met SQLFCI.WS26-MVV.hogent via Windows Authentication. Toon je drie querytabbladen en druk per tab op F5.*

> Hier verbind ik via SSMS met SQLFCI met mijn domeinaccount. Ook sa en hogent werken via SQL-authenticatie. De website gebruikt hogent. De query toont dat SQL nu op server 2 draait.

*Wijs hogent_db aan onder Databases en open Tables. Toon dbo.AspNetUsers.*

> Hier zie je hogent_db, de databank van mijn website.

### 5. IIS (2:12)

*Open https://intranet.WS26-MVV.hogent in Edge op de client. Toon de adresbalk en de aangemelde gebruiker.*

> Op server 1 heb ik de Blazor-app van Orion als nieuwe IIS-site gezet en ingesteld om hogent_db via SQLFCI te gebruiken. Hier open ik de website via HTTPS.

*Klik op het slotje → verbindingsbeveiliging → open het certificaat. Wijs intranet.WS26-MVV.hogent, WS26-MVV-CA en de geldigheid aan.*

> De naam op het certificaat klopt met de adresbalk. Het komt van mijn CA en is geldig tot december 2028.

*Ga op de client naar de CA-console van server3 → Issued Certificates → dubbelklik aanvraag 3.*

> Hier bij Issued Certificates staat hetzelfde certificaat.

*Terug in Edge. Vernieuw de pagina en toon de beveiligingsstatus via het slotje.*

> De client vertrouwt het certificaat en ik krijg geen waarschuwingen.

### 6. Failover

#### 2:47 – Server2 uitschakelen

*Failover Cluster Manager → Nodes (beide Up) → Roles (SQL Server Running op server2).*

> Beide nodes staan op Up. SQL draait op server 2 en die zet ik nu uit.

*Host PowerShell. Toon het commando en pauzeer tijdens de wachttijd.*

```powershell
vagrant halt server2
```

*Hervat. Client → Nodes (server2 Down, server3 Up) → Roles (SQL Server Running op server3).*

> Server 2 staat uit en SQL draait nu op server 3.

*SSMS. Maak opnieuw verbinding via SQLFCI en voer met je domeinaccount, sa en hogent de query opnieuw uit (F5 per tabblad). Refresh Databases en toon hogent_db en dbo.AspNetUsers.*

> Mijn drie logins werken nog via SQLFCI. De query geeft server 3 terug en mijn databank staat er nog.

*Edge. Log uit en opnieuw in met hetzelfde demoaccount. Wijs het mailadres aan.*

> Ik kan ook opnieuw inloggen op de website.

#### 3:50 – Server2 opnieuw opstarten

*Host PowerShell. Toon het commando en pauzeer tijdens het opstarten.*

```powershell
vagrant up server2 --no-provision
```

*Hervat zodra beide nodes Up zijn. Toon Nodes en vervolgens Roles (SQL Server Running op server3).*

> Beide nodes staan terug op Up. SQL blijft op server 3.

#### 4:13 – Server3 uitschakelen

*Host PowerShell. Sluit server3 pas af als beide nodes Up zijn en SQL op server3 draait.*

> Nu zet ik server 3 uit.

```powershell
vagrant halt server3
```

*Pauzeer tijdens het wachten. Hervat en toon Nodes (server3 Down, server2 Up) en Roles (SQL Server Running op server2).*

> Server 3 staat nu uit en SQL draait terug op server 2.

*SSMS. Maak opnieuw verbinding via SQLFCI en voer met je domeinaccount, sa en hogent de query opnieuw uit (F5 per tabblad). Refresh Databases en toon hogent_db en dbo.AspNetUsers.*

> Ook nu werken de drie logins. De query geeft server 2 terug en mijn databank staat er nog.

*Edge. Log uit en opnieuw in met hetzelfde demoaccount. Toon HTTPS en je mailadres.*

> Ook op de website kan ik nog inloggen met hetzelfde account.

### 7. Varia (5:18–5:40)

*Toon nog even de werkende SQL-verbinding in SSMS.*

> Bij de SQL-installatie gaf VirtualBox een netwerknaamfout. Door de driver voor gedeelde mappen tijdelijk te stoppen lukte het. Ook was poort 1433 geblokkeerd. Die heb ik via de firewall op beide nodes toegelaten voor mijn interne netwerk.
>
> Dat was mijn demo van deel 2.

## Na de opname

Start server3 terug op en controleer beide nodes en de SQL-rol.

```powershell
vagrant up server3 --no-provision
```

Kijk de video terug. Controleer de leesbaarheid, je uitleg, de volgorde en de limiet van 6 minuten.

Deel de Panopto-video met `jeroen.courtens@hogent.be` en `pieterjan.maenhaut@hogent.be`. Controleer hun toegang en dien de link in als tekst via de opdrachtenmodule van Orion. **Deadline zondag 13 december 2026 om 15.00 uur.**
