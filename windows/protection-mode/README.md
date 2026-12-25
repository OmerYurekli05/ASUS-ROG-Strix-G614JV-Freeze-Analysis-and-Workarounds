# Windows: Protection mode (experimental)

Keeps the CPU out of deep sleep without the heat of the old method. Switch it on and off from the desktop or the tray icon.

> **We do not know yet whether it prevents the freezes.** Only the temperature has been tested. The long trial began on 2026-12-25.

## Why the old method was replaced

| Method | CPU temperature |
|---|---|
| `IDLEDISABLE` with turbo on (old) | **95 °C**, with loud fans. Do not use it |
| `IDLEDISABLE` with turbo off (new) | 65 °C at most in a 3-minute test, 66 °C in a 10-minute test |

Both new tests were done at light use on 2026-12-25. C3 deep sleep was 0% the whole time. Heavy work gets hotter, so a guard watches the temperature.

## What the two states do

| | Deep sleep | Turbo | Use it for |
|---|---|---|---|
| **On** | Off | Off (about 2.5 GHz) | Reading, browsing, idle |
| **Off** | Allowed | Allowed | Games and heavy work |

It changes only the plugged-in settings, so it does nothing on battery.

## The temperature guard

It checks every 2 seconds:

- **80 °C for 20 seconds, or 90 °C once:** protection pauses. Turbo stays off.
- **72 °C or less for 60 seconds:** protection returns by itself.
- **Turbo switched on by another program:** it is switched off again.
- **Temperature not readable 5 times in a row:** protection pauses.
- **3 pauses in 30 minutes:** it waits for 10 cool minutes.

## Install

Only for an ASUS laptop on which the temperature can be read this way. In an administrator PowerShell, in this folder:

```powershell
powershell -ExecutionPolicy Bypass -File .\install.ps1
```

Then use the desktop shortcuts `Protection mode On` and `Protection mode Off`. Compare the temperature on the tray icon with G-Helper; if they differ by more than 5 °C, uninstall it.

Undo everything:

```powershell
powershell -ExecutionPolicy Bypass -File .\install.ps1 -Remove
```

## What changed from the version that was tested on Windows

The first version ran on the laptop on 2026-12-25 under Turkish names. This one has the same limits, with these improvements:

| Problem in the first version | Now |
|---|---|
| If switching off failed once, it was not tried again | Repeats until the values read back are correct |
| The log stored only the name of the state | It also stores both settings and the C3 share once a minute |
| Every log row counted as one minute | Counts the seconds in which both settings were confirmed |

**This improved version has only been simulated on Linux. It has not run on Windows yet.** See [testing](../../docs/testing.md).

## Known limits

- If the guard stops, the tray icon allows deep sleep again after about 40 seconds. If both stop, the setting stays on.
- It changes only the active power plan. If you switch plans, switch protection off in each plan you used.
- Switching off and uninstalling set turbo mode to 2 (aggressive). If yours was different, set it again.
- It installs a task that runs as SYSTEM. Read the scripts first.

**Unknown risk:** we do not know whether running the laptop this way for a long time can damage the motherboard or other parts. Use it at your own risk.

## How long must the trial be?

At least 114 and preferably 200 protected hours without a freeze. The tray menu shows the total. If it freezes while protection is on, the deep sleep explanation becomes much weaker on Windows.
