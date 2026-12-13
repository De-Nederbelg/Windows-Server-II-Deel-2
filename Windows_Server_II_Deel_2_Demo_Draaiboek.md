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

*Toon de vier VM's in VirtualBox Manager.*

> Dit is de demo van Matthew van Vught voor deel 2. Vanop de client surf ik naar mijn IIS-website op server 1. Via SQLFCI verbindt die met server 2 of 3. Beide nodes gebruiken de iSCSI-opslag op server 1.
>
> Ik koos voor een Failover Cluster Instance omdat de hele SQL-instantie overgaat, inclusief de logins. Bij een gewone Always On Availability Group heb je aparte kopieën van de databank.
>
> Ik installeerde Failover Clustering op beide nodes en maakte SQLCL aan. Met de SQL Server 2025 Evaluation-ISO installeerde ik via PowerShell de FCI op server 2. Daarna voegde ik server 3 toe via AddNode.

### 2. Quorum/witness (0:43)

*Ga naar PowerShell op de client.*

> Quorum bepaalt of mijn cluster verder mag werken. Met beide nodes en de witness heb ik hier drie stemmen. Twee zijn voldoende. Bij uitval kan de andere node met de witness verder. Zo vermijden we dat de nodes apart verderwerken.

*Voer uit en wijs bij de uitvoer de witness Cluster Disk 2 aan.*

```powershell
Get-ClusterQuorum -Cluster SQLCL
```

> Hier zie je welke schijf ik als witness gebruik.

### 3. Windows Failover Cluster (1:05)

*Open Failover Cluster Manager op de client → Nodes.*

> Hier in Failover Cluster Manager op de client staan beide nodes op Up.

*DNS Manager → wijs SQLCL en SQLFCI aan. DHCP → Address Pool.*

> Mijn Windows-cluster SQLCL heeft 192.168.26.50 als vast IP. SQLFCI heeft 192.168.26.51. Beide liggen buiten mijn DHCP-scope, die begint bij 192.168.26.100.

*Terug in Failover Cluster Manager → Storage → Disks. Toon Cluster Disk 2, Disk Witness in Quorum, en SQLData. Ga naar Roles → SQL Server (MSSQLSERVER) (Running, Owner Node server2).*

> Beide schijven zijn Online. De witness is één gigabyte en de SQL-schijf is twintig gigabyte. Hier zie je dat de SQL-rol draait op server 2.

### 4. SQL Server (1:41)

*In SSMS → Connect. Maak verbinding met SQLFCI.WS26-MVV.hogent via Windows Authentication. Toon je drie querytabbladen en druk per tab op F5.*

> Hier verbind ik via SQLFCI. Ik gebruik Windows- en SQL-authenticatie. Dat lukt met mijn domeinaccount, sa en hogent, de SQL-login van de webapp. Deze query toont welke server antwoordt. Nu is dat server 2.

*Wijs hogent_db aan onder Databases en open Tables. Toon dbo.AspNetUsers.*

> Hier zie je hogent_db met de gebruikerstabel. Bij FCI staat de databank op de gedeelde schijf, nu bereikbaar via server 2.

### 5. IIS (2:12)

*Open https://intranet.WS26-MVV.hogent in Edge op de client. Toon de adresbalk.*

> De Blazor-app van Orion draait als nieuwe IIS-site op server 1. Ik paste de connection string aan naar SQLFCI en hogent_db. Hier open ik de site via HTTPS.

*Klik op het slotje → verbindingsbeveiliging → open het certificaat. Wijs naam, uitgever en geldigheid aan.*

> De naam klopt met mijn adresbalk en het certificaat komt van WS26-MVV-CA. Het is geldig tot december 2028.

*Ga op de client naar de CA-console van server3 → Issued Certificates → dubbelklik aanvraag 3.*

> Hier op mijn CA zie je hetzelfde certificaat.

*Terug in Edge. Vernieuw de pagina en toon de beveiligingsstatus via het slotje.*

> De client vertrouwt het certificaat. Ik krijg geen waarschuwingen.

### 6. Failover

#### 2:47 – Server2 uitschakelen

*Failover Cluster Manager → Nodes (beide Up) → Roles (SQL Server Running op server2).*

> Beide nodes staan op Up en SQL draait op server 2. Die zet ik nu uit.

*Host PowerShell. Toon het commando en pauzeer tijdens de wachttijd.*

```powershell
vagrant halt server2
```

*Hervat. Client → Nodes (server2 Down, server3 Up) → Roles (SQL Server Running op server3).*

> Server 2 is weggevallen en server 3 heeft overgenomen.

*SSMS. Verbind zo nodig elk tabblad opnieuw via SQLFCI met je domeinaccount, sa en hogent. F5 per tabblad. Refresh Databases en toon hogent_db en dbo.AspNetUsers.*

> Via dezelfde clusternaam kan ik met alle drie de logins verbinden. Nu krijg ik SERVER3 terug en mijn databank staat er nog.

*Edge. Log uit en opnieuw in met hetzelfde demoaccount. Wijs het mailadres aan.*

> Ook op de website kan ik gewoon opnieuw inloggen.

#### 3:50 – Server2 opnieuw opstarten

*Host PowerShell. Toon het commando en pauzeer tijdens het opstarten.*

```powershell
vagrant up server2 --no-provision
```

*Hervat zodra beide nodes Up zijn. Toon Nodes en vervolgens Roles (SQL Server Running op server3).*

> Beide nodes staan terug op Up. SQL draait nog op server 3, omdat Prevent failback aanstaat.

#### 4:13 – Server3 uitschakelen

*Host PowerShell. Sluit server3 pas af als beide nodes Up zijn en SQL op server3 draait.*

> Nu zet ik de andere actieve node uit.

```powershell
vagrant halt server3
```

*Pauzeer tijdens het wachten. Hervat en toon Nodes (server3 Down, server2 Up) en Roles (SQL Server Running op server2).*

> Nu heeft server 2 terug overgenomen.

*SSMS. Verbind zo nodig elk tabblad opnieuw via SQLFCI met je domeinaccount, sa en hogent. F5 per tabblad. Refresh Databases en toon hogent_db en dbo.AspNetUsers.*

> Ook nu werken mijn drie logins. SERVER2 is terug actief en de databank is er nog.

*Edge. Log uit en opnieuw in met hetzelfde demoaccount. Toon HTTPS en je mailadres.*

> Ik kan nog altijd met hetzelfde account inloggen op de website.

### 7. Varia (5:18–5:40)

*Toon nog even de werkende SQL-verbinding in SSMS.*

> SQL Setup gaf een netwerknaamfout door VirtualBox Shared Folders. Na het tijdelijk stoppen van VBoxSF lukte de installatie. Ook was TCP 1433 geblokkeerd. Na een firewallregel op beide nodes voor mijn interne netwerk werkte SQL.
>
> Dat was mijn demo van deel 2.

## Na de opname

Start server3 terug op en controleer beide nodes en de SQL-rol.

```powershell
vagrant up server3 --no-provision
```

Kijk de video terug. Controleer de leesbaarheid, je uitleg, de volgorde en de limiet van 6 minuten.

Deel de Panopto-video met `jeroen.courtens@hogent.be` en `pieterjan.maenhaut@hogent.be`. Controleer hun toegang en dien de link in als tekst via de opdrachtenmodule van Orion. **Deadline zondag 13 december 2026 om 15.00 uur.**
