# Windows: CPU idle limit

## 1. IDLESTATEMAX: did not work

It was tried as the counterpart of the Ubuntu setting. The value was written, but the CPU still entered deep sleep:

| | Time in deep sleep (C3) |
|---|---|
| Setting enabled | 92.2% |
| Setting undone | 82.9% |

The setting was undone. `limit-cstates.ps1` is here for anyone who wants to repeat the test. `-Status` shows the sleep times and `-Undo` restores the old values.

## 2. IDLEDISABLE alone: too hot

It stops the CPU from sleeping at idle at all. On 2026-12-24 it was on for about 3 minutes with turbo enabled. **The CPU stayed at 95 °C** with loud fans, so it was switched off. Do not use it this way.

## 3. IDLEDISABLE with turbo off: usable temperature

With turbo off, the CPU reached at most 66 °C in a 10-minute test at light use, and C3 was 0%. Whether this prevents the freezes is **not known yet**.

Use [Protection mode](../protection-mode/README.md), which also watches the temperature. To try it by hand for a few minutes, in an administrator Command Prompt with the charger connected:

```bat
powercfg /setacvalueindex SCHEME_CURRENT SUB_PROCESSOR PERFBOOSTMODE 0
powercfg /setacvalueindex SCHEME_CURRENT SUB_PROCESSOR IDLEDISABLE 1
powercfg /setactive SCHEME_CURRENT
```

Undo (2 is the turbo value this laptop had):

```bat
powercfg /setacvalueindex SCHEME_CURRENT SUB_PROCESSOR IDLEDISABLE 0
powercfg /setacvalueindex SCHEME_CURRENT SUB_PROCESSOR PERFBOOSTMODE 2
powercfg /setactive SCHEME_CURRENT
```

- Nothing watches the temperature here. Undo it above 80 °C.
- Task Manager may show the CPU at 100%.
- Changing the power plan or the G-Helper mode can switch turbo on again.

**Unknown risk:** we do not know whether running the laptop this way for a long time can damage the motherboard or other parts. It was not tested. Use it at your own risk.
