# Windows: freeze logging

`install.ps1` starts these scripts at logon:

| Script | What does it do? |
|---|---|
| `crash-logger.ps1` | Writes the state every 3 seconds and creates a report after an unclean shutdown |
| `gpu-fast-logger.ps1` | Records the GPU 4 times per second (only in Ultimate display mode) |
| `stall-detector.ps1` | Records stalls of 400 ms and longer |

```powershell
powershell -ExecutionPolicy Bypass -File .\install.ps1
```

Remove:

```powershell
powershell -ExecutionPolicy Bypass -File .\install.ps1 -Uninstall
```

The scripts run from this folder, so keep it in place. Logs are saved in the `CrashLogs` folder of your user profile. They contain the names of running programs; read them before sharing.
