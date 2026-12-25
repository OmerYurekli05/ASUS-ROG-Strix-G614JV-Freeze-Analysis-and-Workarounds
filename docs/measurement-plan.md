# Measurement plan

Change **one thing** at a time. Otherwise it is impossible to tell what helped.

## At home

| Order | Test | Status |
|---|---|---|
| 1 | [Protection mode](../windows/protection-mode/README.md) on Windows (deep sleep and turbo off) | Temperature test passed; long trial began on 2026-12-25 |
| 2 | Grounded wall socket | Not done |
| 3 | Use without devices powered over USB-C | Not done |
| 4 | MemTest86, at least one full pass | Not done |

**Duration:** Windows had about one unclean shutdown per 38 hours. A test needs at least 114 and preferably 200 hours without a freeze. A short test is misleading: 127 hours once passed without a problem before it froze again.

## Write down at every freeze

- The time, and how long the laptop had been on
- Battery percentage, and whether the charger was connected
- Whether the red LED started with the freeze or later
- What the fans did
- Afterwards, the EC counter: did it go from 4 to 5 ([reader](../bios-ec/reader/README.md))

## Oscilloscope measurement for a repair shop

> A probe that slips on a running board can destroy it. This is work for a technician.

The rail and pin names come from a community analysis of a similar model (G614JI). **Check them against the schematic of this board first.**

| Channel | Signal | Location |
|---|---|---|
| 1 (trigger) | `ALL_SYS_PWRGD` | EC pin 88 |
| 2 | `SYS_PWROK` | EC pin 80 |
| 3 | VCCIN_AUX power-good | MP2940 |
| 4 | Always-on 3.3 V | 5 V / 3.3 V regulator |

1. Trigger: channel 1, falling edge, single shot. Half of the recording should be before the trigger.
2. A 200 ms window in total, at 1 MS/s or more.
3. A normal shutdown also triggers it. Record one first as a reference.
4. Leave the laptop idle until it freezes.

| First to drop | Where to look |
|---|---|
| 3.3 V rail | The 5 V / 3.3 V regulator and the parts it feeds |
| Only VCCIN_AUX power-good | Around the MP2940 |
| `ALL_SYS_PWRGD`, others fine | RAM supply, switched 3.3 V, `SLP_S3#` |
| Power input | BQ24800 and the input transistors |
