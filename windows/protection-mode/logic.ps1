# logic.ps1 - the decisions of the guard. Changes no settings and writes no files, so it can be simulated (test-logic.ps1).
# A short temperature spike is only noted. When it stays hot, idle is allowed again but turbo stays OFF; protection returns after cooling.
$K = @{
    Hot = 80; HotTime = 20   # 80 C or more for 20 s: pause
    Emergency = 90   # 90 C: pause at once
    Cool = 72; CoolTime = 60   # 72 C or less for 60 s: switch on again
    StartMax = 75   # highest temperature at which protection may start
    TurboTime = 10   # wait after turbo was switched off again
    MaxMissing = 5   # this many failed temperature reads in a row: pause
    RepeatWindow = 1800; RepeatCount = 3; RepeatTime = 600   # 3 pauses in 30 min: wait 10 min next time
}
function New-State($request, $id, $i, $b, $now) {
    $s = @{ Mode='off'; Reason=''; Id=$id; Last=$now; Missing=0; HotSince=$null; Peak=0; CoolSince=$null; History=@(); Want=$null }
    if ($request -eq 'on' -or (-not $request -and $i -eq 1)) {
        if ($i -eq 1 -and $b -eq 0) { $s.Mode = 'on' } else { $s.Mode = 'cooling'; $s.Reason = 'start' }
    }
    if ($s.Mode -eq 'off' -and $request -eq 'off' -and $i -eq 1) { $s.Want=@{Idle=0;Boost=2} }   # started with leftovers of protection
    $s
}
# g: T temperature ($null = not readable), I IDLEDISABLE, B turbo, Request, Id.  Returns: Apply (Idle/Boost), Event, Note
function Step-Logic($s, $g, $now) {
    $r = @{ Apply=$null; Event=$null; Note='' }
    if ($now - $s.Last -gt 15) { $s.HotSince=$null; $s.CoolSince=$null; $s.Missing=0 }   # back from sleep: reset the timers
    $s.Last = $now
    if ($null -eq $g.T) { $s.Missing++ } else { $s.Missing = 0 }

    if ($g.Id -ne $s.Id) {      # the user switched it on or off
        $s.Id = $g.Id; $s.Want=$null; $s.HotSince=$null; $s.CoolSince=$null; $s.History=@()
        if ($g.Request -eq 'off') {
            $s.Mode='off'; $s.Reason=''; $s.Want=@{Idle=0;Boost=2}; $r.Apply=$s.Want; return $r
        }
        if ($s.Mode -eq 'on' -and $g.I -eq 1 -and $g.B -eq 0) { $r.Event='on'; return $r }
        $s.Mode='cooling'; $s.Reason='start'; $r.Apply=@{Idle=0;Boost=0}
        if ($null -ne $g.T -and $g.T -gt $K.StartMax) { $r.Event='waiting' }
        return $r
    }

    # Switched off: repeat the change until the values read back match, then stop. Later turbo changes (G-Helper) are left alone.
    if ($s.Want) {
        if ($g.I -eq $s.Want.Idle -and $g.B -eq $s.Want.Boost) { $s.Want=$null; $r.Event='off' }
        else { $r.Apply=$s.Want; $r.Note='normal settings applied again' }
        return $r
    }

    if ($s.Mode -eq 'on') {
        $reason = ''
        if ($g.B -gt 0) { $reason='turbo' }
        elseif ($s.Missing -ge $K.MaxMissing) { $reason='unreadable' }
        elseif ($null -ne $g.T -and $g.T -ge $K.Emergency) { $reason='hot' }
        elseif ($null -ne $g.T -and $g.T -ge $K.Hot) {
            if ($null -eq $s.HotSince) { $s.HotSince=$now; $s.Peak=0 }
            if ($g.T -gt $s.Peak) { $s.Peak=$g.T }
            if ($now - $s.HotSince -ge $K.HotTime) { $reason='hot' }
        }
        elseif ($null -ne $g.T -and $null -ne $s.HotSince) {
            $r.Note = "spike $($s.Peak) C, $([int]($now-$s.HotSince)) s"; $s.HotSince=$null
        }
        if ($reason) {
            $s.Mode='cooling'; $s.Reason=$reason; $s.HotSince=$null; $s.CoolSince=$null
            $s.History = @($s.History | Where-Object { $now - $_ -lt $K.RepeatWindow }) + $now
            $r.Apply=@{Idle=0;Boost=0}; $r.Event=$reason; $r.Note="pause: $reason $($g.T) C"
        }
        elseif ($g.I -ne 1) { $r.Apply=@{Idle=1;Boost=0}; $r.Note='idle setting applied again' }
    }
    elseif ($s.Mode -eq 'cooling') {
        if ($g.I -ne 0 -or $g.B -ne 0) { $r.Apply=@{Idle=0;Boost=0}; $s.CoolSince=$null; return $r }
        if ($s.Reason -eq 'start' -and $s.Missing -eq $K.MaxMissing) { $s.Reason='unreadable'; $r.Event='unreadable' }
        $limit = if ($s.Reason -eq 'start') { $K.StartMax } else { $K.Cool }
        $wait = switch ($s.Reason) { 'start' {0} 'turbo' {$K.TurboTime} default {$K.CoolTime} }
        if (@($s.History | Where-Object { $now - $_ -lt $K.RepeatWindow }).Count -ge $K.RepeatCount) { $wait=$K.RepeatTime }
        if ($null -ne $g.T -and $g.T -le $limit) {
            if ($null -eq $s.CoolSince) { $s.CoolSince=$now }
            if ($now - $s.CoolSince -ge $wait) {
                $r.Event = if ($s.Reason -eq 'start') { 'on' } else { 'back' }
                $s.Mode='on'; $s.Reason=''; $s.CoolSince=$null; $r.Apply=@{Idle=1;Boost=0}
            }
        } else { $s.CoolSince=$null }
    }
    elseif ($g.I -eq 1 -and ($s.Missing -ge $K.MaxMissing -or ($null -ne $g.T -and $g.T -ge $K.Hot))) {
        # protection is off, but something else disabled idle: allow idle again when hot, leave turbo alone
        $r.Apply=@{Idle=0;Boost=$g.B}; $r.Note='idle was disabled while protection is off, allowed again'
    }
    $r
}
