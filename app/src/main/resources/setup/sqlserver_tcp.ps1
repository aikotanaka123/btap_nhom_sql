# sqlserver_tcp.ps1 - used by QLThuVien.exe (SqlServerSetup.java). ASCII only (Windows PowerShell 5.1).
#   -Mode Check : no admin needed. Prints one line per SQL Server instance:
#                 INSTANCE|<name>|<service>|<status>|<starttype>|<tcpEnabled 0/1>|<IPAll TcpPort>|<IPAll TcpDynamicPorts>
#                 or NONE when SQL Server is not installed.
#   -Mode Fix   : needs admin (started with UAC by the app). For the first instance (MSSQLSERVER, then SQLEXPRESS,
#                 then others): enable TCP/IP, set static port 1433, start or restart the SQL Server service.
param(
    [ValidateSet('Check', 'Fix')][string]$Mode = 'Check',
    [string]$LogFile
)
$ErrorActionPreference = 'Stop'
$base = 'HKLM:\SOFTWARE\Microsoft\Microsoft SQL Server'

function Write-Log([string]$m) {
    if ($LogFile) { Add-Content -LiteralPath $LogFile -Value $m -Encoding UTF8 }
    Write-Output $m
}

function Get-Instances {
    $names = Get-ItemProperty -LiteralPath "$base\Instance Names\SQL" -ErrorAction SilentlyContinue
    if (-not $names) { return @() }
    $list = foreach ($p in $names.PSObject.Properties) {
        if ($p.MemberType -ne 'NoteProperty' -or $p.Name -match '^PS(Path|ParentPath|ChildName|Drive|Provider)$') { continue }
        $tcpKey = "$base\$($p.Value)\MSSQLServer\SuperSocketNetLib\Tcp"
        $tcp = Get-ItemProperty -LiteralPath $tcpKey -ErrorAction SilentlyContinue
        $ipAll = Get-ItemProperty -LiteralPath "$tcpKey\IPAll" -ErrorAction SilentlyContinue
        $svcName = if ($p.Name -eq 'MSSQLSERVER') { 'MSSQLSERVER' } else { 'MSSQL$' + $p.Name }
        $svc = Get-Service -Name $svcName -ErrorAction SilentlyContinue
        [pscustomobject]@{
            Name       = $p.Name
            TcpKey     = $tcpKey
            Service    = $svcName
            Status     = if ($svc) { [string]$svc.Status } else { 'Missing' }
            StartType  = if ($svc) { [string]$svc.StartType } else { '' }
            TcpEnabled = if ($tcp) { [int]$tcp.Enabled } else { 0 }
            Port       = if ($ipAll) { [string]$ipAll.TcpPort } else { '' }
            DynPort    = if ($ipAll) { [string]$ipAll.TcpDynamicPorts } else { '' }
        }
    }
    @($list | Sort-Object @{ Expression = { if ($_.Name -eq 'MSSQLSERVER') { 0 } elseif ($_.Name -eq 'SQLEXPRESS') { 1 } else { 2 } } }, Name)
}

try {
    $instances = @(Get-Instances)
    if ($Mode -eq 'Check') {
        if ($instances.Count -eq 0) { Write-Output 'NONE'; exit 0 }
        foreach ($i in $instances) {
            Write-Output ('INSTANCE|{0}|{1}|{2}|{3}|{4}|{5}|{6}' -f $i.Name, $i.Service, $i.Status, $i.StartType, $i.TcpEnabled, $i.Port, $i.DynPort)
        }
        exit 0
    }

    # ---- Fix (admin) ----
    if ($instances.Count -eq 0) { Write-Log 'ERROR|SQL Server is not installed.'; exit 2 }
    $t = $instances[0]
    Write-Log ('TARGET|{0}|{1}' -f $t.Name, $t.Service)
    if ($t.Status -eq 'Missing') { Write-Log ('ERROR|Service {0} not found.' -f $t.Service); exit 2 }

    Set-ItemProperty -LiteralPath $t.TcpKey -Name 'Enabled' -Value 1 -Type DWord
    Set-ItemProperty -LiteralPath "$($t.TcpKey)\IPAll" -Name 'TcpPort' -Value '1433'
    Set-ItemProperty -LiteralPath "$($t.TcpKey)\IPAll" -Name 'TcpDynamicPorts' -Value ''
    Write-Log 'STEP|TCP/IP enabled, port 1433'

    if ($t.StartType -eq 'Disabled') { Set-Service -Name $t.Service -StartupType Automatic }
    $svc = Get-Service -Name $t.Service
    if ($svc.Status -eq 'Running') {
        Restart-Service -Name $t.Service -Force
        Write-Log 'STEP|service restarted'
    } else {
        Start-Service -Name $t.Service
        Write-Log 'STEP|service started'
    }
    (Get-Service -Name $t.Service).WaitForStatus('Running', [TimeSpan]::FromSeconds(90))
    Write-Log 'OK'
    exit 0
} catch {
    Write-Log ('ERROR|' + $_.Exception.Message)
    exit 3
}
