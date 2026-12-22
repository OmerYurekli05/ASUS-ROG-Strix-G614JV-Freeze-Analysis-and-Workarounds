# Windows: display settings

**Result: not shown to stop the freezes.** Unclean shutdowns continued after these settings.

| Script | What does it do? |
|---|---|
| `intel-display-settings.ps1` | Turns off PSR2 on the Intel display side and sets its power plan to maximum performance |
| `mpo-hags-test.ps1` | Turns off MPO or HAGS, one at a time |

Both change the registry, back up the old values and need a reboot. They need an administrator PowerShell.

```powershell
powershell -ExecutionPolicy Bypass -File .\intel-display-settings.ps1
powershell -ExecutionPolicy Bypass -File .\intel-display-settings.ps1 -Undo
```

```powershell
powershell -ExecutionPolicy Bypass -File .\mpo-hags-test.ps1 -Stage MPO
powershell -ExecutionPolicy Bypass -File .\mpo-hags-test.ps1 -Undo
```
