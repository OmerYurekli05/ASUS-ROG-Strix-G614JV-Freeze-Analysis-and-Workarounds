# Windows: CPU idle limit

## 1. IDLESTATEMAX: did not work

It was tried as the counterpart of the Ubuntu setting. The value was written, but the CPU still entered deep sleep:

| | Time in deep sleep (C3) |
|---|---|
| Setting enabled | 92.2% |
| Setting undone | 82.9% |

The setting was undone. `limit-cstates.ps1` is here for anyone who wants to repeat the test. `-Status` shows the sleep times and `-Undo` restores the old values.

## 2. IDLEDISABLE: not tested yet

This is the next test. It stops the CPU from sleeping at idle at all. In an administrator Command Prompt, with the charger connected:

```bat
powercfg /setacvalueindex SCHEME_CURRENT SUB_PROCESSOR IDLEDISABLE 1
powercfg /setactive SCHEME_CURRENT
```

Undo:

```bat
powercfg /setacvalueindex SCHEME_CURRENT SUB_PROCESSOR IDLEDISABLE 0
powercfg /setactive SCHEME_CURRENT
```

- The CPU gets clearly hotter. Watch the temperature and undo the setting if it climbs.
- Task Manager may show the CPU at 100%.
- Changing the power plan or the G-Helper mode can cancel the setting.

**Unknown risk:** we do not know whether running the laptop this way for a long time can damage the motherboard or other parts. It was not tested. Use it at your own risk.
