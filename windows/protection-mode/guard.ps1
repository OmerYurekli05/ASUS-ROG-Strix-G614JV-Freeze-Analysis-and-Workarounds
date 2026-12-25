# guard.ps1 - applies the state and watches the temperature. Runs all the time as SYSTEM (task ProtectionModeGuard).
# Request: request\state.txt ("on ..." or "off ...", users may write it). Decisions: logic.ps1. Status: status.json (read by the tray icon).
# Changes only the plugged-in (AC) power settings. Writes nothing to the EC or the BIOS.
. (Join-Path $PSScriptRoot 'logic.ps1')
$status = Join-Path $PSScriptRoot 'status.json'
$log = Join-Path $PSScriptRoot 'log.csv'
$requestFile = Join-Path $PSScriptRoot 'request\state.txt'
Add-Type -TypeDefinition @'
using System; using System.Runtime.InteropServices;
public static class Power {
  static Guid sub=new Guid("54533251-82be-4824-96c1-47b60b740d00");
  public static Guid Idle=new Guid("5d76a2ca-e8c0-402f-a133-2158492d58ad"), Boost=new Guid("be337238-0d82-4146-a960-4f3749d470c7");
  [DllImport("powrprof.dll")] static extern uint PowerGetActiveScheme(IntPtr r, out IntPtr g);
  [DllImport("powrprof.dll")] static extern uint PowerSetActiveScheme(IntPtr r, ref Guid g);
  [DllImport("powrprof.dll")] static extern uint PowerReadACValueIndex(IntPtr r, ref Guid s, ref Guid u, ref Guid a, out uint v);
  [DllImport("powrprof.dll")] static extern uint PowerWriteACValueIndex(IntPtr r, ref Guid s, ref Guid u, ref Guid a, uint v);
  [DllImport("kernel32.dll")] static extern IntPtr LocalFree(IntPtr p);
  [StructLayout(LayoutKind.Sequential)] struct SPS { public byte Ac, Flag, Pct, Sys; public int Life, Full; }
  [DllImport("kernel32.dll")] static extern bool GetSystemPowerStatus(out SPS s);
  static Guid Scheme(){ IntPtr p; if(PowerGetActiveScheme(IntPtr.Zero,out p)!=0) throw new Exception("cannot read the power plan"); Guid g=(Guid)Marshal.PtrToStructure(p,typeof(Guid)); LocalFree(p); return g; }
  public static int Read(Guid a){ Guid s=Scheme(); uint v; if(PowerReadACValueIndex(IntPtr.Zero,ref s,ref sub,ref a,out v)!=0) throw new Exception("cannot read the setting"); return (int)v; }
  public static void Write(int idle,int boost){ Guid s=Scheme(); uint h;
    if(idle==0){ h=PowerWriteACValueIndex(IntPtr.Zero,ref s,ref sub,ref Idle,0); h|=PowerSetActiveScheme(IntPtr.Zero,ref s); h|=PowerWriteACValueIndex(IntPtr.Zero,ref s,ref sub,ref Boost,(uint)boost); }
    else { h=PowerWriteACValueIndex(IntPtr.Zero,ref s,ref sub,ref Boost,(uint)boost); h|=PowerSetActiveScheme(IntPtr.Zero,ref s); h|=PowerWriteACValueIndex(IntPtr.Zero,ref s,ref sub,ref Idle,1); }
    h|=PowerSetActiveScheme(IntPtr.Zero,ref s); if(h!=0) throw new Exception("cannot write the setting "+h); }
  public static bool OnCharger(){ SPS s; return !GetSystemPowerStatus(out s) || s.Ac!=0; }
}
'@
$script:wmi = $null
function Get-CpuTemperature {
    try {
        if (-not $script:wmi) {
            $o = Get-CimInstance -Namespace root/wmi -ClassName AsusAtkWmi_WMNB -ErrorAction Stop | Select-Object -First 1
            $m = (Get-CimClass -Namespace root/wmi -ClassName AsusAtkWmi_WMNB -ErrorAction Stop).CimClassMethods['DSTS']
            $g = @($m.Parameters | Where-Object { $_.Qualifiers.Name -contains 'In' })[0].Name
            $c = @($m.Parameters | Where-Object { $_.Qualifiers.Name -contains 'Out' })[0].Name
            $script:wmi = @{ O = $o; G = $g; C = $c }
        }
        $r = Invoke-CimMethod -InputObject $script:wmi.O -MethodName DSTS -Arguments @{ $script:wmi.G = [uint32]0x00120094 } -ErrorAction Stop
        $v = [int64]$r.($script:wmi.C); $t = $v -band 0xFFFF
        if ((($v -band 0x10000) -eq 0) -or $t -lt 15 -or $t -gt 115) { return $null }
        return [int]$t
    } catch { $script:wmi = $null; return $null }
}
function Get-Request {
    try {
        if ((Get-Item $requestFile -ErrorAction Stop).Length -gt 100) { return $null }
        $x = [IO.File]::ReadAllText($requestFile).Trim()
        if ($x -match '^(on|off)\b') { return @{ Request=$Matches[1]; Id=$x } }
    } catch { }
    $null
}
function Get-DeepSleep {   # C3 share of the last second in %, empty when it cannot be read
    try { [math]::Round((Get-Counter '\Processor Information(_Total)\% C3 Time' -SampleInterval 1 -MaxSamples 1 -ErrorAction Stop).CounterSamples[0].CookedValue) } catch { '' }
}
function Add-Log($state, $t, $i, $b, $c3, $sec, $note) {
    try { Add-Content $log ("{0:yyyy-MM-dd HH:mm:ss};{1};{2};{3};{4};{5};{6};{7}" -f (Get-Date), $state, $t, $i, $b, $c3, [int]$sec, $note) -Encoding ASCII -ErrorAction Stop } catch { }
}
if (-not (Test-Path $log)) { 'time;state;temp_c;idledisable;turbo;c3_percent;protected_seconds;note' | Set-Content $log -Encoding ASCII }
$sw = [Diagnostics.Stopwatch]::StartNew()
$req = Get-Request; if (-not $req) { $req = @{ Request=''; Id='' } }
$s = New-State $req.Request $req.Id ([Power]::Read([Power]::Idle)) ([Power]::Read([Power]::Boost)) 0
$ev = @{ Id=''; Type=''; Temp=$null }; $oldState=''; $lastRow=-999; $last=0; $protected=0; $wasOn=$false
while ($true) {
    try {
        $t = Get-CpuTemperature; $new = Get-Request; if ($new) { $req = $new }
        $now = $sw.Elapsed.TotalSeconds
        $i = [Power]::Read([Power]::Idle); $b = [Power]::Read([Power]::Boost); $ac = [Power]::OnCharger()
        # Count only time that was really protected: on the charger and both settings confirmed at both ends. Gaps (sleep) are skipped.
        $isOn = $ac -and $s.Mode -eq 'on' -and $i -eq 1 -and $b -eq 0
        if ($isOn -and $wasOn -and $now - $last -le 15) { $protected += $now - $last }
        $wasOn = $isOn; $last = $now
        $r = Step-Logic $s @{ T=$t; I=$i; B=$b; Request=$req.Request; Id=$req.Id } $now
        if ($r.Apply) { [Power]::Write($r.Apply.Idle, $r.Apply.Boost) }
        if ($r.Event) { $ev = @{ Id=(Get-Date -Format 'yyyyMMddHHmmssfff'); Type=$r.Event; Temp=$t } }
        $state = if ($s.Mode -eq 'on' -and -not $ac) { 'on-battery' } else { $s.Mode }   # the settings do nothing on battery
        $minute = $now - $lastRow -ge 60
        if ($state -ne $oldState -or $r.Note -or $minute) {
            $c3 = if ($minute) { Get-DeepSleep } else { '' }
            Add-Log $state $t $i $b $c3 $protected $r.Note; $protected = 0; $lastRow = $now; $oldState = $state
        }
        $j = [pscustomobject]@{ Time=(Get-Date).ToString('s'); Temp=$t; State=$s.Mode; Reason=$s.Reason; Request=$req.Request; Charger=$ac; Event=$ev.Id; EventType=$ev.Type; EventTemp=$ev.Temp } | ConvertTo-Json
        [IO.File]::WriteAllText($status, $j)
    } catch { Add-Log 'error' '' '' '' '' 0 ($_.Exception.Message -replace '[;\r\n]',' '); Start-Sleep 5 }
    Start-Sleep 2
}
