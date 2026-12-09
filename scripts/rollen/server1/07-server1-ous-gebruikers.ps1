# Maakt de OUs en gebruikers aan en zet de beheerders in Domain Admins.
# Namen en eigen wachtwoorden kun je hieronder aanpassen

# Parameters vanuit vagrantfile
param(
    [Parameter(Mandatory = $true)]
    [string]$Wachtwoord
)


$ErrorActionPreference = 'Stop'

# hier kun je aanpassingen maken voor ou namen en gebruikers
$domeinNaam = 'WS26-MVV.hogent'
$basisPad = (Get-ADDomain -Server 'server1').DistinguishedName
$ous = @('Beheerders', 'Gebruikers', 'Personeel')
# Leeg wachtwoord = algemeen wachtwoord uit de Vagrantfile
# Een eigen wachtwoord vul je hieronder per gebruiker in.
$gebruikers = @(
    @{ Login = 'matthewvv'; Naam = 'Matthew van Vught'; OU = 'Beheerders'; Beheerder = $true; Wachtwoord = 'Nederbelg26!' }
    @{ Login = 'beheerder2'; Naam = 'Beheerder 2'; OU = 'Beheerders'; Beheerder = $true; Wachtwoord = '' }
    @{ Login = 'gebruiker1'; Naam = 'Gebruiker 1'; OU = 'Gebruikers'; Beheerder = $false; Wachtwoord = '' }
    @{ Login = 'gebruiker2'; Naam = 'Gebruiker 2'; OU = 'Gebruikers'; Beheerder = $false; Wachtwoord = '' }
)

# Gaat alle items in ous af dat zijn er dus 3 momenteel
foreach ($naam in $ous) {
    $ou = Get-ADOrganizationalUnit -Filter { Name -eq $naam } -SearchBase $basisPad -SearchScope OneLevel -Server 'server1'
    if (-not $ou) {
        New-ADOrganizationalUnit -Name $naam -Path $basisPad -Server 'server1'
    }
}

# gaat alle items in gebruikers af om ze zo een voor een aan te maken
foreach ($gegevens in $gebruikers) {
    $login = $gegevens.Login
    $ouPad = "OU=$($gegevens.OU),$basisPad"

    # een eigen wachtwoord bij de gebruiker krijgt voorrang op het algemene
    $gekozenWachtwoord = $Wachtwoord
    if ($gegevens.Wachtwoord) {
        $gekozenWachtwoord = $gegevens.Wachtwoord
    }
    $veiligWachtwoord = ConvertTo-SecureString $gekozenWachtwoord -AsPlainText -Force
    
    #controle of gebruiker al bestaat
    $gebruiker = Get-ADUser -Filter { SamAccountName -eq $login } -Server 'server1'
    if (-not $gebruiker) {
        New-ADUser -Name $gegevens.Naam -SamAccountName $login -Path $ouPad `
            -AccountPassword $veiligWachtwoord -Enabled $true -ChangePasswordAtLogon $false -Server 'server1'
    }
    else {
        # Bij opnieuw uitvoeren wordt het wachtwoord bijgewerkt en zo nodig de OU aangepast.
        Set-ADAccountPassword -Identity $login -Reset -NewPassword $veiligWachtwoord -Server 'server1'
        if (-not (Get-ADUser -Filter { SamAccountName -eq $login } -SearchBase $ouPad -SearchScope OneLevel -Server 'server1')) {
            Move-ADObject -Identity $gebruiker.DistinguishedName -TargetPath $ouPad -Server 'server1'
        }
    }
    Set-ADUser -Identity $login -DisplayName $gegevens.Naam -UserPrincipalName "$login@$domeinNaam" -Enabled $true -Server 'server1'

    # alleen beheerders toevoegen aan Domain Admins
    $leden = Get-ADGroupMember -Identity 'Domain Admins' -Server 'server1'
    if ($gegevens.Beheerder -and $leden.SamAccountName -notcontains $login) {
        Add-ADGroupMember -Identity 'Domain Admins' -Members $login -Server 'server1'
    }
    elseif (-not $gegevens.Beheerder -and $leden.SamAccountName -contains $login) {
        Remove-ADGroupMember -Identity 'Domain Admins' -Members $login -Confirm:$false -Server 'server1'
    }
    Write-Host "Gebruiker ingesteld: $login, OU $($gegevens.OU)."
}
