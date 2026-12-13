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
- `dnsmgmt.msc` → verbind met server1 → **Forward Lookup Zones → WS26-MVV.hogent**. Zet de A-records SQLCL (.50) en SQLFCI (.51) in beeld.
- `dhcpmgmt.msc` → server3 → **IPv4 → Scope → Address Pool** (.100–.200). Laat dit venster openstaan.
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

Test F5 in alle drie tabs (SERVER2). Hou de login, databank en resultaten leesbaar. Klap **Databases → hogent_db → Tables** open. Verbind na een uitval zo nodig opnieuw via **Query → Connection → Change Connection** met dezelfde servernaam en login. Controleer daarna dat hogent_db nog geselecteerd is. Rechtsklik op Databases → Refresh om de lijst te vernieuwen.

**Panopto.** Neem in Panopto het scherm op waarop je de host en client toont, met microfoon en webcam. Hou wachtwoorden uit beeld. Lees het draaiboek op je gsm of tweede scherm. Pauzeer alleen tijdens het wachten op opstarten, afsluiten of de overname. Hervat vóór je het resultaat toont. Oefen één keer met de timer. Richttijd **5:40**, maximaal **6:00**.

## Opname – volgorde van de Excel-checklist

### 1. Introductie (0:00)

*Toon de vier VM's in VirtualBox Manager en wijs de servers aan.*

> Dit is de demo van Matthew van Vught voor deel 2. Op server 1 draait IIS en daar staat de gedeelde opslag. Server 2 en 3 vormen het SQL-cluster. De website en SSMS op de client gebruiken SQL Server Failover Cluster Instance.

*Keuze voor FCI en waarom.*

> Ik heb gekozen voor FCI omdat server 2 en server 3 dezelfde gedeelde opslag gebruiken voor hun databank. Bij een Always On Availability Group zou iedere server een aparte kopie van de databank moeten hebben. Het leek mij handiger als die syncronisatie tussen 2 databanken niet moet gebeuren.

*Installatie en configuratie van het SQL-cluster.*

> De opslag is gedeeld via iSCSI (eye-scuzzy). Op beide nodes is Failover Clustering geïnstalleerd en het cluster heet SQLCL. De FCI is op server 2 geïnstalleerd met de sql server ISO en dan is Server 3 is toegevoegd via AddNode.

### 2. Quorum/witness (0:48)

*Open Failover Cluster Manager op de client → SQLCL.*

> De twee nodes en de witness hebben elk één stem. Als één node uitvalt, blijven er twee van de drie stemmen over. Dat is genoeg om het cluster te laten werken.

*Ga naar Storage → Disks. Wijs bij Cluster Disk 2 **Disk Witness in Quorum** aan onder Assigned To. Toon dat beide schijven Online zijn.*

> Cluster Disk 2 is ingesteld als disk witness en staat op Online.

### 3. Windows Failover Cluster (1:06)

*Klik in dezelfde Failover Cluster Manager op Nodes.*

> Zoals je kan zien staan beide nodes op Up.

*DNS Manager → wijs de A-records SQLCL (192.168.26.50) en SQLFCI (192.168.26.51) aan. Schakel kort naar DHCP → server3 → IPv4 → Scope → Address Pool en wijs 192.168.26.100–192.168.26.200 aan.*

> Hier staan de DNS-records van SQLCL en SQLFCI. Beide hebben een vast IP-adres buiten de DHCP-scope. Die loopt van .100 tot .200.

*Terug in Failover Cluster Manager → Roles. Toon SQL Server (MSSQLSERVER) (Running, Owner Node server2).*

> De nodes zijn Up, de schijven zijn Online en SQL draait op server 2.

### 4. SQL Server (1:41)

*In SSMS → Connect. Maak verbinding met SQLFCI.WS26-MVV.hogent via Windows Authentication. Toon je drie querytabbladen en druk per tab op F5.*

> Hier is SSMS verbonden met SQLFCI via mijn domeinaccount. Ook met sa en hogent lukt het via SQL-authenticatie. De website gebruikt hogent. De query geeft telkens server 2 terug.

*Wijs hogent_db aan onder Databases en open Tables. Toon dbo.AspNetUsers.*

> Dit is hogent_db, de databank van mijn website.

### 5. IIS (2:12)

*Open https://intranet.WS26-MVV.hogent in Edge op de client. Toon de adresbalk en de aangemelde gebruiker.*

> Dit is de Blazor-app van Orion, de nieuwe IIS-site op server 1. De connection string is aangepast naar SQLFCI en hogent_db. De website is bereikbaar via HTTPS.

*Klik op het slotje → verbindingsbeveiliging → open het certificaat. Wijs intranet.WS26-MVV.hogent, WS26-MVV-CA en de geldigheid aan.*

> De naam op het certificaat klopt met de adresbalk. Het is uitgegeven door mijn eigen CA en is nog geldig.

*Ga op de client naar de CA-console van server3 → Issued Certificates → dubbelklik aanvraag 3.*

> Bij Issued Certificates staat datzelfde certificaat.

*Ga kort terug naar Edge en wijs de beveiligingsstatus aan.*

> Dankzij het groepsbeleid uit deel 1 vertrouwt de client de CA. Zoals je ziet zijn er geen waarschuwingen.

### 6. Failover

#### 2:47 – Server2 uitschakelen

*Failover Cluster Manager → Nodes (beide Up) → Roles (SQL Server Running op server2).*

> Beide nodes staan op Up en SQL draait op server 2. Die zet ik nu uit.

*Host PowerShell. Toon het commando en pauzeer tijdens de wachttijd.*

```powershell
vagrant halt server2
```

*Hervat zodra SQL op server3 Running is. Client → Nodes (server2 Down, server3 Up) → Roles (SQL Server Running op server3).*

> Server 2 staat op Down en SQL draait nu op server 3.

*SSMS. Maak opnieuw verbinding via SQLFCI en voer met je domeinaccount, sa en hogent de query opnieuw uit (F5 per tabblad). Refresh Databases en wijs hogent_db aan.*

> De drie logins werken nog via SQLFCI. De query geeft nu server 3 terug en de databank staat er nog.

*Edge. Log uit en opnieuw in met hetzelfde demoaccount. Wijs het mailadres aan.*

> Zoals je ziet is het ook gelukt om opnieuw in te loggen op de website.

#### 3:50 – Server2 opnieuw opstarten

*Host PowerShell. Toon het commando en pauzeer tijdens het opstarten.*

```powershell
vagrant up server2 --no-provision
```

*Hervat zodra beide nodes Up zijn. Toon Nodes en vervolgens Roles (SQL Server Running op server3).*

> Beide nodes staan terug op Up en SQL draait nog op server 3.

#### 4:13 – Server3 uitschakelen

*Host PowerShell. Sluit server3 pas af als beide nodes Up zijn en SQL op server3 draait.*

> Server 3 is nog actief. Die zet ik nu uit.

```powershell
vagrant halt server3
```

*Pauzeer tijdens het wachten. Hervat als SQL op server2 Running is. Toon Nodes (server3 Down, server2 Up) en Roles (SQL Server Running op server2).*

> Server 3 staat op Down en SQL draait terug op server 2.

*SSMS. Maak opnieuw verbinding via SQLFCI en voer met je domeinaccount, sa en hogent de query opnieuw uit (F5 per tabblad). Refresh Databases en wijs hogent_db aan.*

> Zoals je ziet werken de drie logins nog. De query geeft server 2 terug en de databank staat er nog.

*Edge. Log uit en opnieuw in met hetzelfde demoaccount. Toon HTTPS en je mailadres.*

> Ook op de website is het inloggen met hetzelfde account gelukt.

### 7. Varia (5:18–5:40)

*Laat de werkende website met je ingelogde account in beeld staan.*

> Bij de SQL-installatie was er een fout met de netwerknaam. Door de driver voor gedeelde mappen van VirtualBox tijdelijk te stoppen is dat opgelost. Poort 1433 was ook geblokkeerd en is op beide nodes toegelaten in de firewall. Daarna werkte de verbinding.
>
> Dat was mijn demo van deel 2.

## Na de opname

Start server3 terug op en controleer beide nodes en de SQL-rol.

```powershell
vagrant up server3 --no-provision
```

Kijk de video terug. Controleer de leesbaarheid, je uitleg, de volgorde en de limiet van 6 minuten.

Deel de Panopto-video met `jeroen.courtens@hogent.be` en `pieterjan.maenhaut@hogent.be`. Controleer hun toegang en dien de link in als tekst via de opdrachtenmodule van Orion. **Deadline zondag 13 december 2026 om 15.00 uur.**
