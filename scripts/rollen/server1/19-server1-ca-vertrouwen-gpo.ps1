# Haalt het CA-certificaat op bij server3 en zet het in een GPO.
# Via die GPO vertrouwen de computers in het domein onze CA

param(
    [Parameter(Mandatory = $true)]
    [string]$Wachtwoord
)

$ErrorActionPreference = 'Stop'
$domeinNaam = 'WS26-MVV.hogent'
$gpoNaam = 'WS26-MVV-CA vertrouwen'
$certificaatPad = 'C:\WS2\Certificaten\WS26-MVV-CA.cer'
$basisPad = (Get-ADDomain -Server 'server1').DistinguishedName

$installatie = Install-WindowsFeature -Name GPMC -IncludeManagementTools
if (-not $installatie.Success) { throw 'Installatie van de Group Policy-tools mislukt.' }
if ($installatie.RestartNeeded -eq 'Yes') { throw 'Herstart server1 en herhaal deze stap.' }

# Aanmelden bij server3 om het publieke CA-certificaat op te halen
# De externe sessie geeft het wachtwoord niet vanzelf door, dus we geven het hier mee.
$veiligWachtwoord = ConvertTo-SecureString $Wachtwoord -AsPlainText -Force
$aanmelding = New-Object System.Management.Automation.PSCredential -ArgumentList 'WS26-MVV\Administrator',$veiligWachtwoord
New-Item -ItemType Directory -Path 'C:\WS2\Certificaten' -Force | Out-Null
$uri = "http://server3.$domeinNaam/certsrv/certnew.cer?ReqID=CACert&Renewal=0&Enc=b64"
Invoke-WebRequest -Uri $uri -Credential $aanmelding -UseBasicParsing -TimeoutSec 60 -OutFile $certificaatPad
$certificaat = New-Object System.Security.Cryptography.X509Certificates.X509Certificate2 -ArgumentList $certificaatPad
if ($certificaat.Subject -notlike 'CN=WS26-MVV-CA,*' -or $certificaat.Subject -ne $certificaat.Issuer) {
    throw 'De download bevat niet het verwachte rootcertificaat.'
}

# GPO aanmaken als die nog niet bestaat
$gpo = Get-GPO -All -Domain $domeinNaam -Server 'server1' | Where-Object DisplayName -eq $gpoNaam
if (-not $gpo) {
    $gpo = New-GPO -Name $gpoNaam -Domain $domeinNaam -Server 'server1'
}


# Het certificaat komt als binaire registerwaarde in de GPO.
# HKLM betekent dat dit computerbeleid is
# De thumbprint is de unieke vingerafdruk van het certificaat en bepaalt de registersleutel.
$sleutel = "HKLM\Software\Policies\Microsoft\SystemCertificates\Root\Certificates\$($certificaat.Thumbprint)"
$gegevens = $certificaat.Export([System.Security.Cryptography.X509Certificates.X509ContentType]::SerializedCert)
Set-GPRegistryValue -Guid $gpo.Id -Domain $domeinNaam -Server 'server1' `
    -Key $sleutel -ValueName Blob -Type Binary -Value $gegevens | Out-Null

# aan het hele domein koppelen, zodat de computers onze CA vertrouwen
$link = (Get-GPInheritance -Target $basisPad -Domain $domeinNaam -Server 'server1').GpoLinks |
    Where-Object GpoId -eq $gpo.Id
if (-not $link) {
    New-GPLink -Guid $gpo.Id -Target $basisPad -Domain $domeinNaam -Server 'server1' -LinkEnabled Yes | Out-Null
}
else {
    Set-GPLink -Guid $gpo.Id -Target $basisPad -Domain $domeinNaam -Server 'server1' -LinkEnabled Yes | Out-Null
}
& gpupdate.exe /target:computer /force /wait:60
if ($LASTEXITCODE -ne 0) { throw 'Groepsbeleid kon niet worden bijgewerkt op server1.' }
Write-Host 'CA-vertrouwens-GPO ingesteld en gekoppeld aan het domein.'
