# test-logic.ps1 - simulation of logic.ps1. Changes no real setting. Every step counts as 2 s.
. (Join-Path $PSScriptRoot 'logic.ps1')
$script:failed=0
function Check($name,$ok){ if($ok){"PASS  $name"}else{$script:failed++;"FAIL  $name"} }
function Start($request='on',$i=1,$b=0){ $script:s=New-State $request 'k0' $i $b 0; $script:p=@{I=$i;B=$b}; $script:n=0; $script:ol=@(); $script:nt=@(); $script:ist=$request; $script:kim='k0' }
function Run($t,$sec){ for($x=0;$x -lt $sec;$x+=2){ $script:n+=2; $r=Step-Logic $script:s @{T=$t;I=$script:p.I;B=$script:p.B;Request=$script:ist;Id=$script:kim} $script:n
  if($r.Apply){$script:p.I=$r.Apply.Idle;$script:p.B=$r.Apply.Boost}; if($r.Event){$script:ol+=$r.Event}; if($r.Note){$script:nt+=$r.Note} } }
function Pick($m,$k){ $script:ist=$m; $script:kim=$k }
Start; Run 66 600;                         Check 'normal use: stays on, no notice' ($s.Mode -eq 'on' -and $ol.Count -eq 0)
Start; Run 85 10; Run 68 20;             Check '85 C for 10 s: stays on, noted' ($s.Mode -eq 'on' -and $p.I -eq 1 -and $ol.Count -eq 0 -and "$nt" -match 'spike 85')
Start; 1..20|%{Run 84 6; Run 70 6};      Check 'repeated short spikes: stays on' ($s.Mode -eq 'on' -and $ol.Count -eq 0)
Start; Run 82 24;                          Check '82 C for 20 s: pause, idle allowed, turbo OFF' ($s.Mode -eq 'cooling' -and $p.I -eq 0 -and $p.B -eq 0 -and "$ol" -eq 'hot')
Run 70 50;                                Check 'no return before 60 s of cooling' ($s.Mode -eq 'cooling')
Run 70 14;                                Check 'returns after cooling' ($s.Mode -eq 'on' -and $p.I -eq 1 -and "$ol" -eq 'hot back')
Start; Run 91 2;                           Check 'above 90 C: pause at once' ($s.Mode -eq 'cooling' -and "$ol" -eq 'hot')
Run 78 600;                               Check 'no return while warm' ($s.Mode -eq 'cooling' -and $p.I -eq 0)
Start; $p.B=2; Run 75 2;                   Check 'turbo switched on from outside: off at once' ($p.B -eq 0 -and $p.I -eq 0 -and "$ol" -eq 'turbo')
Run 68 14;                                Check 'returns after turbo' ($s.Mode -eq 'on' -and "$ol" -eq 'turbo back')
Start; 1..3|%{Run 91 2; Run 65 64}; $a=$s.Mode; Run 65 500; $b1=$s.Mode; Run 65 100; Check '3 pauses in 30 min: waits 10 min, then returns' ($a -eq 'cooling' -and $b1 -eq 'cooling' -and $s.Mode -eq 'on')
Start; Run $null 8; $a=$s.Mode; Run $null 2; Check '5 failed temperature reads: pause' ($a -eq 'on' -and $s.Mode -eq 'cooling' -and "$ol" -eq 'unreadable')
Start; Pick 'off' 'k1'; Run 66 4;          Check 'switched off: idle and turbo allowed' ($s.Mode -eq 'off' -and $p.I -eq 0 -and $p.B -eq 2 -and "$ol" -eq 'off')
Run 95 600;                               Check 'off at 95 C: does not interfere' ($p.B -eq 2 -and "$ol" -eq 'off')
Pick 'on' 'k2'; Run 88 20;             Check 'switched on while hot: waits, turbo off' ($s.Mode -eq 'cooling' -and $p.I -eq 0 -and $p.B -eq 0 -and "$ol" -eq 'off waiting')
Run 74 4;                                 Check 'below 75 C: switches on' ($s.Mode -eq 'on' -and $p.I -eq 1 -and "$ol" -eq 'off waiting on')
Start; Run 82 10; $n+=3600; Run 82 4;    Check 'back from sleep: old timer is dropped' ($s.Mode -eq 'on')
Start 'on' 0 2; Run 60 6;              Check 'start with request on, normal settings: switches on' ($s.Mode -eq 'on' -and $p.I -eq 1 -and $p.B -eq 0)
Start; $p.I=0; Run 66 2;                   Check 'idle setting changed from outside: applied again' ($p.I -eq 1)
function RunFailing($sec){ for($x=0;$x -lt $sec;$x+=2){ $script:n+=2; $r=Step-Logic $script:s @{T=66;I=$script:p.I;B=$script:p.B;Request=$script:ist;Id=$script:kim} $script:n; if($r.Event){$script:ol+=$r.Event} } }   # every write fails
Start; Pick 'off' 'k1'; RunFailing 20; $a=$ol.Count; Run 66 4; Check 'switching off failed: repeats, reports only when confirmed' ($a -eq 0 -and $p.I -eq 0 -and $p.B -eq 2 -and "$ol" -eq 'off')
Start 'off' 1 0; Run 66 4;                    Check 'start with request off, protection left on: restores normal' ($p.I -eq 0 -and $p.B -eq 2)
Start 'off' 0 2; Run 66 4; $p.B=0; Run 66 60;  Check 'off: a later turbo choice of the user is left alone' ($p.B -eq 0 -and $ol.Count -eq 0)
Start; Pick 'off' 'k1'; RunFailing 6; Pick 'on' 'k2'; Run 66 6; Check 'switched on again during a failed switch off: on wins' ($s.Mode -eq 'on' -and $p.I -eq 1 -and $p.B -eq 0)
"RESULT: $(if($script:failed){"$($script:failed) FAILED"}else{'all passed'})"; exit $script:failed
