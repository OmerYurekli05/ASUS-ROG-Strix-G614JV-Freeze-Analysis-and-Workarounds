# tray.ps1 - tray icon and on-screen notices. Runs as the user (task ProtectionModeTray). Reads status.json.
param([string]$Folder = $PSScriptRoot, [string]$Lock = 'ProtectionModeTray')
$isNew = $false; $mutex = New-Object Threading.Mutex($true, "Local\$Lock", [ref]$isNew); if (-not $isNew) { exit }
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type -ReferencedAssemblies System.Windows.Forms, System.Drawing -TypeDefinition @'
using System; using System.Drawing; using System.Runtime.InteropServices; using System.Windows.Forms;
public class Notice : Form {
  [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
  [DllImport("user32.dll")] public static extern bool DestroyIcon(IntPtr h);
  protected override bool ShowWithoutActivation { get { return true; } }
  protected override CreateParams CreateParams { get { var c=base.CreateParams; c.ExStyle |= 0x08000000|0x80|0x8; return c; } }
}
'@
[void][Notice]::SetProcessDPIAware()
$colors = @{ on='#2E9E5B'; off='#2F6FDE'; cooling='#E08A00'; error='#D03A3A'; battery='#7A7F87' }
function New-TrayIcon($letter, $color) {
    $b = New-Object Drawing.Bitmap 32,32; $g = [Drawing.Graphics]::FromImage($b); $g.SmoothingMode='AntiAlias'; $g.TextRenderingHint='AntiAliasGridFit'
    $g.FillEllipse((New-Object Drawing.SolidBrush ([Drawing.ColorTranslator]::FromHtml($color))), 0,0,31,31)
    $f = New-Object Drawing.Font 'Segoe UI',19,([Drawing.FontStyle]::Bold),([Drawing.GraphicsUnit]::Pixel)
    $sf = New-Object Drawing.StringFormat; $sf.Alignment='Center'; $sf.LineAlignment='Center'
    $g.DrawString($letter,$f,[Drawing.Brushes]::White,(New-Object Drawing.RectangleF 0,0,32,32),$sf); $g.Dispose()
    [Drawing.Icon]::FromHandle($b.GetHicon())
}
$icons = @{ on=(New-TrayIcon 'P' $colors.on); off=(New-TrayIcon '-' $colors.off); cooling=(New-TrayIcon '~' $colors.cooling); error=(New-TrayIcon '!' $colors.error); battery=(New-TrayIcon 'P' $colors.battery) }
$deg = [char]176 + 'C'
$script:window = $null
function Show-Notice($title, $text, $color, $seconds) {
    if ($script:window) { $script:window.Close() }
    $o = [Drawing.Graphics]::FromHwnd([IntPtr]::Zero); $k = $o.DpiX/96; $o.Dispose()
    $f = New-Object Notice; $f.FormBorderStyle='None'; $f.StartPosition='Manual'; $f.TopMost=$true; $f.AutoScaleMode='None'; $f.BackColor=[Drawing.Color]::FromArgb(32,33,36)
    $en=[int](370*$k); $ic=[int](18*$k); $width=$en-2*$ic
    $s = New-Object Windows.Forms.Panel; $s.BackColor=[Drawing.ColorTranslator]::FromHtml($color); $s.SetBounds(0,0,[int](6*$k),2000)
    $a = New-Object Windows.Forms.Label; $a.Text=$title; $a.ForeColor='White'; $a.Font=New-Object Drawing.Font 'Segoe UI Semibold',12; $a.AutoSize=$true; $a.MaximumSize=New-Object Drawing.Size $width,0; $a.Location=New-Object Drawing.Point $ic,([int](12*$k))
    $m = New-Object Windows.Forms.Label; $m.Text=$text; $m.ForeColor=[Drawing.Color]::FromArgb(215,217,221); $m.Font=New-Object Drawing.Font 'Segoe UI',10; $m.AutoSize=$true; $m.MaximumSize=New-Object Drawing.Size $width,0
    $f.Controls.AddRange(@($a,$m,$s)); $m.Location=New-Object Drawing.Point $ic,([int]($a.Top+$a.PreferredHeight+4*$k))
    $boy=[int]($m.Top+$m.PreferredHeight+14*$k); $c=[Windows.Forms.Screen]::PrimaryScreen.WorkingArea
    $f.SetBounds($c.Right-$en-[int](12*$k), $c.Bottom-$boy-[int](12*$k), $en, $boy)
    $z = New-Object Windows.Forms.Timer; $z.Interval=$seconds*1000; $z.Tag=$f; $z.add_Tick({ param($x) $x.Stop(); $x.Tag.Close() }); $f.Tag=$z
    $close={ param($x) $x.FindForm().Close() }; $a.add_Click($close); $m.add_Click($close); $f.add_Click($close)
    $f.add_FormClosed({ param($x) $x.Tag.Stop(); if ($script:window -eq $x) { $script:window=$null } })
    $script:window=$f; $f.Show(); $z.Start()
}
function Show-Event($type, $c, $ac = $true) {
    if ($type -in 'on','back' -and -not $ac) { Show-Notice 'Protection mode is on' 'You are on battery, so it does nothing. It works when the charger is connected.' $colors.battery 8; return }
    switch ($type) {
        'on'         { Show-Notice 'Protection mode is on' "Turbo and deep sleep are off. CPU $c $deg." $colors.on 6 }
        'off'        { Show-Notice 'Protection mode is off' 'Turbo and deep sleep are allowed. Switch protection on again after gaming.' $colors.off 7 }
        'waiting'    { Show-Notice 'Protection mode is waiting' "CPU $c $deg. It switches on by itself at 75 $deg." $colors.cooling 8 }
        'hot'        { Show-Notice "The CPU got hot: $c $deg" 'Protection is paused and turbo stays off. It returns after cooling. For games or heavy work, switch it off.' $colors.cooling 15 }
        'turbo'      { Show-Notice 'Turbo was switched on, now off again' 'This usually happens when the G-Helper mode changes. Protection returns shortly.' $colors.cooling 10 }
        'unreadable' { Show-Notice 'The temperature cannot be read' 'Protection is paused for safety. It returns when the temperature can be read again.' $colors.error 15 }
        'back'       { Show-Notice 'Protection mode is on again' "CPU $c $deg." $colors.on 6 }
    }
}
function Set-Protection($p) { & (Join-Path $PSScriptRoot 'switch.ps1') -Protection $p -Folder $Folder }
$ni = New-Object Windows.Forms.NotifyIcon; $menu = New-Object Windows.Forms.ContextMenuStrip
$mState=$menu.Items.Add('...'); $mState.Enabled=$false; $mHours=$menu.Items.Add('...'); $mHours.Enabled=$false; [void]$menu.Items.Add('-')
$mOn=$menu.Items.Add('Switch protection on'); $mOff=$menu.Items.Add('Switch protection off'); [void]$menu.Items.Add('-'); $mK=$menu.Items.Add('Open the log')
$mOn.add_Click({ Set-Protection 'On' }); $mOff.add_Click({ Set-Protection 'Off' }); $mK.add_Click({ Start-Process notepad.exe "`"$Folder\log.csv`"" })
$menu.add_Opening({ try { $n=0; foreach ($l in [IO.File]::ReadAllLines("$Folder\log.csv")) { $x=0; if ([int]::TryParse($l.Split(';')[6], [ref]$x)) { $n+=$x } }; $mHours.Text = "Protected time: {0:N1} hours" -f ($n/3600) } catch { } })
$ni.ContextMenuStrip=$menu; $ni.Icon=$icons.error; $ni.Text='Protection mode starting'; $ni.Visible=$true
$ni.add_MouseClick({ param($x,$e) if ($e.Button -eq 'Left') { Show-Notice $mState.Text "Right-click the icon to change it." $script:color 5 } })
$script:lastEvent=$null; $script:dead=0; $script:color=$colors.error; $script:pinned=$false; $script:tries=0
function Update-Tray {
    $d=$null; try { $d = [IO.File]::ReadAllText("$Folder\status.json") | ConvertFrom-Json } catch { }
    $alive = $d -and ((Get-Date)-[datetime]$d.Time).TotalSeconds -lt 20
    if (-not $alive) {
        $script:dead++; $kind='error'; $text='The temperature guard is not running'
        if ($script:dead -eq 20) {   # about 40 s without an answer: allow idle again, because nothing watches the temperature (turbo stays off)
            powercfg /setacvalueindex SCHEME_CURRENT SUB_PROCESSOR IDLEDISABLE 0; powercfg /setactive SCHEME_CURRENT
            Show-Notice 'The temperature guard stopped' 'Protection mode was switched off for safety. Restart the laptop.' $colors.error 20
        }
    } else {
        $script:dead=0; $kind=$d.State; $tc="$($d.Temp) $deg"
        $text = switch ($d.State) { 'on' {"Protection on, $tc"} 'off' {"Protection off, $tc"} default {"Protection paused, cooling, $tc"} }
        if ($d.State -eq 'on' -and -not $d.Charger) { $kind='battery'; $text="Protection has no effect on battery, $tc" }
        if ($null -eq $script:lastEvent) { $script:lastEvent = $d.Event }
        elseif ($d.Event -ne $script:lastEvent) { $script:lastEvent=$d.Event; Show-Event $d.EventType $d.EventTemp $d.Charger }
        $mOn.Checked = $d.Request -eq 'on'; $mOff.Checked = $d.Request -eq 'off'
    }
    $script:color=$colors[$kind]; $ni.Icon=$icons[$kind]; $ni.Text=$text; $mState.Text=$text
    if (-not $script:pinned -and $script:tries++ -lt 30) {   # show this icon on the taskbar instead of the "^" menu (once; if the user hides it later, leave it)
        Get-ChildItem 'HKCU:\Control Panel\NotifyIconSettings' -ErrorAction SilentlyContinue | ForEach-Object {
            $p=Get-ItemProperty $_.PSPath
            if ($p.InitialTooltip -eq 'Protection mode starting') { $script:pinned=$true; if ($null -eq $p.IsPromoted) { Set-ItemProperty $_.PSPath IsPromoted 1 -Type DWord } }
        }
    }
}
$timer = New-Object Windows.Forms.Timer; $timer.Interval=2000; $timer.add_Tick({ try { Update-Tray } catch { } }); $timer.Start()
try { Update-Tray } catch { }
[Windows.Forms.Application]::Run()
