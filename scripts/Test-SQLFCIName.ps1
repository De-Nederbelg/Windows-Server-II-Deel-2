# Alleen-lezen controle van de SQL FCI-netwerknaam, op server2 als domeinbeheerder.
# Microsoft: https://learn.microsoft.com/windows/win32/api/lmserver/nf-lmserver-netservergetinfo
$ErrorActionPreference = 'Stop'
Write-Host "Account: $(whoami)"

Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;

public static class WS2NameCheck {
    [DllImport("Netapi32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)]
    public static extern uint NetServerGetInfo(string servername, uint level, out IntPtr bufptr);

    [DllImport("Netapi32.dll", ExactSpelling = true)]
    public static extern uint NetApiBufferFree(IntPtr buffer);
}
'@

$names = @('SQLFCI', '\\SQLFCI', 'SQLFCI.WS26-MVV.hogent', 'WS2NAMECHECK')
foreach ($name in $names) {
    $buffer = [IntPtr]::Zero
    try {
        Write-Host "Controle van $name ..."
        $code = [WS2NameCheck]::NetServerGetInfo($name, 101, [ref]$buffer)
        $message = (New-Object System.ComponentModel.Win32Exception -ArgumentList ([int]$code)).Message
        Write-Host ('{0}: {1} - {2}' -f $name, $code, $message)
    }
    finally {
        if ($buffer -ne [IntPtr]::Zero) {
            [void][WS2NameCheck]::NetApiBufferFree($buffer)
        }
    }
}

Write-Host "`nNetwerkproviders:"
(Get-ItemProperty -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Control\NetworkProvider\Order' -Name ProviderOrder).ProviderOrder

$summary = 'C:\Program Files\Microsoft SQL Server\170\Setup Bootstrap\Log\Summary.txt'
if (Test-Path -LiteralPath $summary) {
    Write-Host "`nSQL Setup - relevante instellingen:"
    Select-String -LiteralPath $summary -SimpleMatch -Pattern 'Final result:', 'Exit code (Decimal):', 'FAILOVERCLUSTERNETWORKNAME:', 'FAILOVERCLUSTERIPADDRESSES:' | ForEach-Object { $_.Line.Trim() }
}
