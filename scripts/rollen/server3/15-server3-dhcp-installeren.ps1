# Installeert DHCP op server3 en stelt de scope, uitsluiting en DNS-opties in.
# Alleen de interne kaart deelt adressen uit, zonder gateway

$ErrorActionPreference = 'Stop'
$scopeId = '192.168.26.0'
$installatie = Install-WindowsFeature -Name DHCP -IncludeManagementTools
if (-not $installatie.Success) { throw 'Installatie van DHCP mislukt.' }
if ($installatie.RestartNeeded -eq 'Yes') { throw 'Herstart server3 en herhaal deze stap.' }

Set-Service DHCPServer -StartupType Automatic
Start-Service DHCPServer
$groepen = Get-LocalGroup | Where-Object Name -in @('DHCP Administrators','DHCP Users')
if (@($groepen).Count -lt 2) { Add-DhcpServerSecurityGroup }

# DHCP mag alleen op de interne kaart IPv4-adressen uitdelen
# DHCPv6 laten we uit.
foreach ($binding in (Get-DhcpServerv4Binding)) {
    Set-DhcpServerv4Binding -InterfaceAlias $binding.InterfaceAlias -BindingState ($binding.InterfaceAlias -eq 'Ethernet 2')
}
foreach ($binding in (Get-DhcpServerv6Binding)) {
    Set-DhcpServerv6Binding -InterfaceAlias $binding.InterfaceAlias -BindingState $false
}

# scope aanmaken van .100 tot .200
if (-not (Get-DhcpServerv4Scope | Where-Object ScopeId -eq $scopeId)) {
    Add-DhcpServerv4Scope -Name 'WS26-MVV' -StartRange '192.168.26.100' -EndRange '192.168.26.200' `
        -SubnetMask '255.255.255.0' -State InActive
}
Set-DhcpServerv4Scope -ScopeId $scopeId -StartRange '192.168.26.100' -EndRange '192.168.26.200' -LeaseDuration (New-TimeSpan -Days 8)

# .151 tot .200 uitsluiten
# Daardoor worden alleen adressen van .100 tot .150 uitgedeeld.
$uitsluiting = Get-DhcpServerv4ExclusionRange -ScopeId $scopeId |
    Where-Object { $_.StartRange -eq '192.168.26.151' -and $_.EndRange -eq '192.168.26.200' }
if (-not $uitsluiting) {
    Add-DhcpServerv4ExclusionRange -ScopeId $scopeId -StartRange '192.168.26.151' -EndRange '192.168.26.200'
}


# DNS-servers en domeinnaam meegeven via DHCP
# Optie 6 is DNS, optie 15 is de domeinnaam.
Set-DhcpServerv4OptionValue -ScopeId $scopeId -DnsServer '192.168.26.10','192.168.26.20' -DnsDomain 'WS26-MVV.hogent' -Force

# geen interne gateway uitdelen, internet loopt via de andere kaart (NAT)
if (Get-DhcpServerv4OptionValue | Where-Object OptionId -eq 3) {
    Remove-DhcpServerv4OptionValue -OptionId 3
}
if (Get-DhcpServerv4OptionValue -ScopeId $scopeId | Where-Object OptionId -eq 3) {
    Remove-DhcpServerv4OptionValue -ScopeId $scopeId -OptionId 3
}
# DHCP mag geen DNS-records aanmaken
Set-DhcpServerv4DnsSetting -ScopeId $scopeId -DynamicUpdates Never
Set-DhcpServerv4Scope -ScopeId $scopeId -State Active
Restart-Service DHCPServer
Write-Host 'DHCP ingesteld. Script 16 autoriseert server3; script 23 stelt de firewall in.'
