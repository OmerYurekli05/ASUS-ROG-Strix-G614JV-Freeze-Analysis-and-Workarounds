# How the scripts were tested

Tested on 2026-12-22 on Ubuntu 22.04, after the scripts were translated to English.

| Part | Test | Result |
|---|---|---|
| Ubuntu scripts | Install, use, undo and report steps run in a sandbox. `nvidia-smi`, `systemctl`, `update-grub` and similar commands were stand-ins | Passed |
| Windows scripts | Checked with PSScriptAnalyzer for Windows PowerShell 5.1, then run in PowerShell 7.7 on Linux. The registry, `powercfg`, scheduled tasks and `nvidia-smi.exe` were stand-ins, and the administrator check was skipped | Passed |
| EC kernel module | Built with gcc 12.3 for kernel 6.8.0-149 | Builds; the translated build was not loaded |
| EC decoder | Run on two saved EC reads | Same values as before |
| Event log reader | Run on real `System.evtx` and `Application.evtx` files | Same 5 unclean shutdowns and 102 normal sessions |
| EC analysis scripts | Run on the BIOS 334 file | Passed |
| LED measurement | Run on the freeze video | About 0.52 s per blink |

**What this does not prove:** the English Windows scripts have not been run on a real Windows installation yet. Earlier versions with the same purpose were used there. The tests show that the scripts work as written, not that they stop the freezes.

The tests found one bug, now fixed: `freeze-logger-setup.sh` waited forever when no log file existed yet.
