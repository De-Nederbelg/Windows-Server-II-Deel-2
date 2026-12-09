# Stelt per server de firewall in voor de rollen uit deel 1.
# Vagrant houdt toegang via NAT, de serverrollen zijn alleen intern bereikbaar

$ErrorActionPreference = 'Stop'
$server = $env:COMPUTERNAME
$internNetwerk = '192.168.26.0/24'

# per server bepalen welke rolregels nodig zijn
switch ($server) {
    'server1' {
        $rolRegels = @(
            # DNS en DNS-beheer
            'DNSSrv-DNS-TCP-In', 'DNSSrv-DNS-UDP-In'
            'DNSSrv-RPC-TCP-In', 'DNSSrv-RPCEPMAP-TCP-In'
            # AD: aanmelden, gebruikers opzoeken en wachtwoorden wijzigen
            'ADDS-LDAP-TCP-In', 'ADDS-LDAP-UDP-In', 'ADDS-LDAPGC-TCP-In'
            'ADDS-Kerberos-TCP-In', 'ADDS-Kerberos-UDP-In'
            'ADDS-Kerberos-Password-TCP-In', 'ADDS-Kerberos-Password-UDP-In'
            # Domeinbeheer, tijd en groepsbeleid.
            'ADDS-RPC-TCP-In', 'ADDS-RPCEPMAP-TCP-In'
            'ADWS-TCP-In', 'W32Time-NTP-UDP-In', 'FPS-SMB-In-TCP'
        )
    }
    'server2' {
        $rolRegels = @(
            # DNS en DNS-beheer
            'DNSSrv-DNS-TCP-In', 'DNSSrv-DNS-UDP-In'
            'DNSSrv-RPC-TCP-In', 'DNSSrv-RPCEPMAP-TCP-In'
        )
    }
    'server3' {
        $rolRegels = @(
            # DHCP-beheer vanaf de client
            'Microsoft-Windows-DHCP-ClientSvc-RPC-TCP-In'
            'Microsoft-Windows-DHCP-ClientSvc-RPCSS-TCP-In'
            # CA-beheer vanaf de client.
            'Microsoft-Windows-CertificateServices-CertSvc-DCOM-In'
            'Microsoft-Windows-CertificateServices-CertSvc-RPC-EPMAP-In'
            'Microsoft-Windows-CertificateServices-CertSvc-RPC-NP-In'
            'Microsoft-Windows-CertificateServices-CertSvc-RPC-TCP-In'
        )
    }
    default { throw 'Dit firewallscript is alleen voor server1, server2 en server3.' }
}

$huidigeRegels = Get-NetFirewallRule -PolicyStore PersistentStore -Direction Inbound
# eerst controleren of alle nodige rolregels bestaan
$ontbrekendeRegels = $rolRegels | Where-Object { $_ -notin $huidigeRegels.Name }
if ($ontbrekendeRegels) {
    throw "Ontbrekende firewallregels: $($ontbrekendeRegels -join ', '). Controleer de geinstalleerde rollen."
}

# De actieve basisregels voor DHCP en netwerkverkeer behouden we.
$basisRegels = $huidigeRegels | Where-Object {
    $_.Enabled -eq 'True' -and $_.Action -eq 'Allow' -and
    ($_.Name -in @('CoreNet-DHCP-In', 'CoreNet-DHCPV6-In', 'CoreNet-ICMP4-DUFRAG-In') -or
     $_.Name -like 'CoreNet-ICMP6-*')
}


# eigen regels alleen aanmaken als ze nog ontbreken
if ($server -eq 'server1') { $eigenRegels = @('WS2-SSH-In') }
else { $eigenRegels = @('WS2-WinRM-In') }
if ($server -in @('server1', 'server3')) { $eigenRegels += 'WS2-HTTP-In' }
if ($server -eq 'server1') { $eigenRegels += 'WS2-AD-ICMP-In' }
if ($server -eq 'server3') { $eigenRegels += 'WS2-DHCPv4-In' }
foreach ($naam in $eigenRegels) {
    if ($naam -notin $huidigeRegels.Name) {
        New-NetFirewallRule -Name $naam -DisplayName $naam -Enabled False | Out-Null
    }
}

# SSH op server1, WinRM op server2 en server3 voor Vagrant
# Alleen de host mag hiervoor via NAT verbinden.
# 10.0.2.2 is het adres waarlangs de host de VM via NAT bereikt
if ($server -eq 'server1') {
    Set-NetFirewallRule -Name 'WS2-SSH-In' -NewDisplayName 'Vagrant - SSH via NAT' -Enabled True -Direction Inbound -Action Allow -Profile Any `
        -Protocol TCP -LocalPort 22 -InterfaceAlias 'Ethernet' -RemoteAddress '10.0.2.2'
}
else {
    Set-NetFirewallRule -Name 'WS2-WinRM-In' -NewDisplayName 'Vagrant - WinRM via NAT' -Enabled True -Direction Inbound -Action Allow -Profile Any `
        -Protocol TCP -LocalPort 5985 -InterfaceAlias 'Ethernet' -RemoteAddress '10.0.2.2'
}

# rolregels beperken tot de interne kaart en het interne subnet
Set-NetFirewallRule -Name $rolRegels -Enabled True -Action Allow -Profile Any `
    -InterfaceAlias 'Ethernet 2' -RemoteAddress $internNetwerk

# HTTP voor het intranet en het CA-portaal toelaten.
if ($server -in @('server1', 'server3')) {
    Set-NetFirewallRule -Name 'WS2-HTTP-In' -NewDisplayName 'HTTP - intranet of CA-portaal' -Enabled True -Action Allow -Profile Any `
        -Protocol TCP -LocalPort 80 -InterfaceAlias 'Ethernet 2' -RemoteAddress $internNetwerk
}
# Intern pingen naar server1 toelaten voor AD-controles
if ($server -eq 'server1') {
    Set-NetFirewallRule -Name 'WS2-AD-ICMP-In' -NewDisplayName 'AD - bereikbaarheid van de domeincontroller' -Enabled True -Action Allow -Profile Any `
        -Protocol ICMPv4 -IcmpType 8 -InterfaceAlias 'Ethernet 2' -RemoteAddress $internNetwerk
}
# DHCP toelaten op de interne kaart, ook als de client nog geen IP-adres heeft.
# Daarom beperken we deze regel op de kaart en niet op het bronadres
if ($server -eq 'server3') {
    Set-NetFirewallRule -Name 'WS2-DHCPv4-In' -NewDisplayName 'DHCPv4 - adressen uitdelen' -Enabled True -Action Allow -Profile Any `
        -Protocol UDP -LocalPort 67 -RemotePort 68 -InterfaceAlias 'Ethernet 2' -RemoteAddress Any
}

# firewall aan: inkomend blokkeren, uitgaand toestaan
Set-NetFirewallProfile -Name 'Domain', 'Private', 'Public' -Enabled True -DefaultInboundAction Block -DefaultOutboundAction Allow
# Overige inkomende Allow-regels uitschakelen.
# Standaard blokkeren is niet genoeg, bestaande Allow-regels blijven anders actief
$toegestaan = @($basisRegels.Name) + $rolRegels + $eigenRegels
Get-NetFirewallRule -PolicyStore PersistentStore -Enabled True -Direction Inbound -Action Allow |
    Where-Object { $_.Name -notin $toegestaan } | Disable-NetFirewallRule
Write-Host "Firewall ingesteld op $server."
