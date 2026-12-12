# Windows Server II – Deel 2: demo-draaiboek

**Matthew van Vught · 3B2 · 2026–2027**  
**Doel: maximaal 6 minuten opgenomen tijd. Richtduur: 5:35, met 25 seconden reserve.**  
Deadline: zondag 13 december 2026 om 15.00 uur.

Dit is een spiekbriefje voor je eigen opname. De technische opstelling en beide uitvaltests zijn al geslaagd; de opname moet het resultaat zichtbaar bewijzen.

## Voor je begint (niet opnemen)

Controleer eerst `vagrant status`. Start de bestaande VM's die uitstaan vanaf de host, in de scripts-map. Wacht steeds op de vorige VM.

```powershell
vagrant up server1 --no-provision
vagrant up server2 --no-provision
vagrant up server3 --no-provision
vagrant up client --no-provision
```

- [ ] Beide clusternodes staan Up; SQL-rol Running op server2. Verplaats de rol naar server2 indien nodig. Prevent failback blijft aan.
- [ ] Witness en SQLData staan Online. Server1 en de client blijven tijdens beide uitvaltests aan.
- [ ] Open op de client: Failover Cluster Manager, DNS Manager (zone WS26-MVV.hogent op server1), SSMS, Edge en de Certification Authority-console op server3 (Issued Certificates, aanvraag 3).
- [ ] SSMS: zorg voor drie verbindingen via **SQLFCI.WS26-MVV.hogent**: Windows Authentication, SQL Server Authentication als sa en als hogent. Gebruik de query hieronder. Voor dit labo is Trust server certificate in SSMS aangevinkt; de HTTPS-website moet juist zonder uitzondering vertrouwd zijn.
- [ ] Edge: open **https://intranet.WS26-MVV.hogent**. Het testaccount demo@ws26-mvv.hogent bestaat al. Houd de wachtwoorden buiten beeld.
- [ ] Host PowerShell staat klaar in de scripts-map. Panopto neemt het scherm met de host en client-VM op; gebruik microfoon en webcam. Pauzeer tijdens het wachten op booten, afsluiten en failover, maar toon de opdracht vóór de pauze en het resultaat erna.

## Query voor SSMS

Op elk van de drie verbindingen kun je dezelfde query uitvoeren. Na een failover eventueel de queryverbinding opnieuw verbinden met dezelfde virtuele SQL-naam. Gebruik niet de fysieke servernaam als SQL-adres.

```sql
USE [hogent_db];

SELECT SERVERPROPERTY('MachineName') AS Clusternaam,
       SERVERPROPERTY('ComputerNamePhysicalNetBIOS') AS ActieveNode,
       ORIGINAL_LOGIN() AS IngelogdAls,
       DB_NAME() AS Databank;

SELECT name, physical_name
FROM sys.database_files;

SELECT Email, EmailConfirmed
FROM dbo.AspNetUsers;
```

Verwacht: SQLFCI, SERVER2 of SERVER3, de juiste login, hogent_db, data- en logbestand op S: en dezelfde demo-gebruiker met EmailConfirmed = 1. Vergroot desnoods de kolom physical_name zodat S: duidelijk zichtbaar is.

## Opname – volgorde en spreektekst

De tijden hieronder zijn **opgenomen tijd**, dus zonder de wachttijd tijdens Panopto-pauzes.

### 0:00–0:35 | Architectuur

**Toon:** Failover Cluster Manager, server2 en server3, en de SQL Server-rol.

> Ik heb voor een Failover Cluster Instance gekozen in plaats van een Always On Availability Group. Bij FCI draait één SQL-instantie op een van twee mogelijke nodes met gedeelde iSCSI-opslag, in plaats van afzonderlijke kopieën van de databank. De applicatie en SSMS gebruiken dezelfde clusternaam, SQLFCI. Ik heb Failover Clustering en SQL Server 2025 op server2 en server3 geïnstalleerd, eerst de FCI en daarna de tweede node toegevoegd.

### 0:35–1:15 | Quorum, cluster en DNS

**Toon:** Nodes beide Up; Roles: SQL Server Running, owner server2; Storage > Disks: Witness (1 GB) als Disk Witness in Quorum, SQLData (20 GB). In DNS Manager: records SQLCL en SQLFCI.

> Voor quorum gebruiken we de stemmen van de nodes en een disk witness. Zo kan het cluster bij uitval van één node een meerderheid behouden; quorum voorkomt dat afzonderlijke delen van het cluster dezelfde rol beheren. De gedeelde SQLData-schijf staat op S:. SQLCL heeft adres 192.168.26.50 voor clusterbeheer en SQLFCI heeft 192.168.26.51 voor SQL. Beide adressen liggen buiten mijn DHCP-scope van .100 tot .200.

### 1:15–1:55 | SQL en gebruikers

**Toon:** SSMS, verbonden met SQLFCI.WS26-MVV.hogent. Voer de query uit bij Windows Authentication, sa en hogent. Toon ook hogent_db onder Databases.

> Ik verbind met de virtuele SQL-naam, niet rechtstreeks met server2. De domeinlogin, de SQL-beheerlogin sa en de aparte app-login hogent werken. Hier staat SERVER2 als actieve node. De databank en het logbestand staan op de gedeelde S:-schijf, en mijn testaccount zit in AspNetUsers.

### 1:55–2:30 | IIS en HTTPS

**Toon:** Edge met de HTTPS-URL, de werkende Blazor-app en het ingelogde account. Open het browsercertificaat (naam, uitgever). Schakel naar Certification Authority op de client; toon Issued Certificates, aanvraag 3, Web Server.

> De Blazor-app draait op IIS op server1 en gebruikt de SQL-cluster. Het HTTPS-certificaat is uitgegeven door mijn eigen domein-CA WS26-MVV-CA. Hier zie je het certificaat ook op de CA; de client vertrouwt het zonder waarschuwingen.

### 2:30–3:35 | Uitvaltest 1: server2

**Toon op de host:**

```powershell
vagrant halt server2
```

Pauzeer tijdens het wachten. Hervat zodra SQL Running is op server3.

**Toon:** Nodes: server2 Down, server3 Up. Roles: SQL op server3. SSMS opnieuw verbinden via SQLFCI en de query uitvoeren als domeinbeheerder, sa en hogent. Log uit en opnieuw in op de HTTPS-app met het bestaande demoaccount.

> Server2 is nu echt uitgeschakeld. SQL is automatisch overgenomen door server3. Ik gebruik nog steeds dezelfde SQL-naam en dezelfde logins. De databank en het testaccount zijn intact. Ook opnieuw inloggen op de webapp werkt.

### 3:35–3:55 | Server2 terug opstarten

**Toon op de host:**

```powershell
vagrant up server2 --no-provision
```

Pauzeer tijdens het wachten; hervat wanneer beide nodes Up zijn.

**Toon:** Beide nodes Up; SQL blijft Running op server3.

> Server2 is terug beschikbaar. De SQL-rol blijft op server3 omdat automatische failback uitstaat.

### 3:55–5:00 | Uitvaltest 2: server3

**Toon op de host:**

```powershell
vagrant halt server3
```

Pauzeer tijdens het wachten; hervat wanneer SQL Running is op server2.

**Toon:** Nodes: server3 Down, server2 Up. Roles: SQL op server2. SSMS opnieuw verbinden en dezelfde query uitvoeren (in elk geval één login en hogent; toon ook de andere login als de tijd het toelaat). Log op de HTTPS-app uit en opnieuw in.

> Nu is server3 uitgeschakeld. Server2 heeft de SQL-rol opnieuw overgenomen. Dezelfde databank en het bestaande account zijn nog altijd bereikbaar, en de website werkt ook in deze situatie.

### 5:00–5:35 | Probleem en oplossing, afronden

> Tijdens SQL Setup gaf VirtualBox Shared Folders een fout bij de controle van de SQL-clusternaam. Ik heb VBoxSF tijdelijk gestopt zodat de installatie lukte. Die driver is daarna opnieuw gestart. Beide SQL-nodes hebben ook een beperkte firewallregel voor TCP 1433 op het virtuele SQL-adres. Beide uitvaltests zijn nu geslaagd.

Herstel desgewenst nog tijdens de opname; pauzeer terwijl server3 boot:

```powershell
vagrant up server3 --no-provision
```

Toon beide nodes Up. Stop de opname vóór 6:00. Als de tijd te kort wordt, herstel server3 na de opname.

## Indienen

- [ ] Controleer dat de opgenomen video korter is dan 6 minuten, met duidelijke beelden, webcam en verstaanbare uitleg. Een goede, gestructureerde opname hoeft niet elk installatiecommando opnieuw uit te voeren.
- [ ] Controleer alle criteria op het werkblad **Demo deel 2** van checklist-demo.xlsx.
- [ ] Deel de Panopto-video met beide lectoren: jeroen.courtens@hogent.be en pieterjan.maenhaut@hogent.be.
- [ ] Controleer dat zij toegang hebben.
- [ ] Plaats de opnamelink in de opdrachtmodule op Orion vóór zondag 13/12/2026 om 15.00 uur.

## Belangrijk

Geen snapshots terugzetten, geen provisioning opnieuw uitvoeren en geen `--force` gebruiken. Laat server1 altijd aan tijdens de uitvaltests. Laat bij het afronden beide nodes opnieuw Up komen. Als iets onverwacht faalt, herstel eerst de uitgeschakelde node en los het probleem op voor je de volgende node uitschakelt.
