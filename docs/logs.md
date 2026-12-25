# What the logs show

An "unclean shutdown" means Windows recorded that it was not shut down properly. It can be a freeze or a forced power-off; the log cannot tell them apart.

## Ubuntu

Four freezes in a row on 2026-11-22:

| Boot | Next boot or last record | Approximate time |
|---|---|---|
| 11:32 | 13:18 | 1 h 45 min |
| 13:18 | 13:59 | 41 min |
| 13:59 | 14:06 | 7 min |
| 14:06 | 14:56 | 50 min |

- The per-second log looks normal until the last line: CPU idle, GPU at 46 °C, 0 PCIe errors, charger connected.
- There was no kernel error, the hardware lockup detector did not fire, and the SysRq keys did not respond.
- The CPU idle limit was added at 15:12 that day. **No freeze of this type** happened up to 2026-12-22: 52 boots, about 97 hours.
- The NVIDIA driver was also updated on 2026-12-04, inside that period. The idle limit is therefore not the only thing that changed.
- A different problem appeared on 2026-11-28: the GPU stopped answering twice while the CPU kept running. The cause was not found.

## Windows, 2026-10-20 to 2026-11-24 (our own logger)

Data: [windows-last-samples.csv](../data/windows-last-samples.csv)

- There are 17 unclean-shutdown reports, 15 of them with measurements.
- All have bugcheck code 0, so there was no blue screen.
- The GPU clock lock was enabled on 2026-10-21. In 9 later reports, the last sample is at most 8 minutes before the next boot. **In all nine, the GPU was running at the locked values.** One of them also has a power-button record.
- So the clock lock does not stop the freezes completely on Windows.
- The charger was connected and the battery at 100% in every report. The same is true for all 11,784 samples outside the freezes, so this does not point to a cause.

Two rows have inconsistent clocks: at 11-05 12:19 and 11-11 23:34 the last sample appears to be after the boot. At 10-29 13:41, 11-12 17:36 and 11-24 the last sample is very old. None of these rows are counted in the 9 above.

## Windows, 2026-11-14 to 2026-12-22 (event log)

| Boot | Last trace | Uptime |
|---|---|---|
| 11-14 19:56 | 23:16 | 3 h 20 min |
| 11-24 14:48 | 16:28 | 1 h 40 min |
| 11-24 18:44 | 19:04 | 19 min |
| 12-20 10:39 | 10:42 | 3 min |
| 12-21 09:53 | 13:19 | 3 h 25 min |

- All have bugcheck code 0, and there is no hardware error record (WHEA) at the time of a freeze. Two informational WHEA records exist from 11-15; their meaning is not known.
- 102 sessions ended normally, about 181 hours in total. 23 of them were longer than 3 hours.
- About 127 hours passed without a problem between 11-24 and 12-20, then it happened twice in two days. A long quiet period does not mean it is fixed.
- There is no fixed "freezes after X hours" pattern.

## Windows, 2026-12-24 and 2026-12-25

| Boot | Last trace | Uptime |
|---|---|---|
| 12-24 12:28 | 13:22 | 54 min |
| 12-25 19:55 | 22:13 | 2 h 18 min |

- The red LED blinked fast in both. Bugcheck code 0 in both.
- On 12-25 the laptop was idle, about 28 minutes after a game. Charger connected, battery at 100%, GPU at 46 °C.
- The EC counter for charge faults stayed at 4 after both. This does not rule out a charge fault, because a new count can be lost before it is saved.
- `IDLEDISABLE` was not on in either freeze.
- On 12-24, after about 3 hours switched off, Windows could not use the hardware clock at boot and the time was about 197 minutes behind. An informational WHEA record belongs to the same boot. It happened once, so it proves nothing.
- These two are not included in the table below.

## How much did the GPU clock lock help on Windows?

| Period | Unclean shutdowns | Per day | Change |
|---|---|---|---|
| Before the lock, 10-16 to 10-21 | 7 in 5 days | 1.40 | – |
| After the lock, 10-21 to 12-22 | 18 in 62 days | 0.29 | about 79% fewer |
| Only the later part, 11-14 to 12-22 | 5 in 38 days | 0.13 | about 91% fewer |

The owner's own estimate is about 90%. These numbers are rough:

- They count calendar days, not hours of use. Ubuntu was also used in the later period, so Windows ran less.
- The period before the lock is short.
- Other settings were changed too.
- The logs confirm the locked values up to 11-12. The later event log does not record GPU clocks.

## Causes that were ruled out or became less likely

| Check | Result |
|---|---|
| Overheating | Temperatures were normal in the recorded freezes |
| One operating system | It happens on both |
| Only the power adapter | It has also happened on battery |
| RAM | Short test under Windows: 23 passes, 0 errors. MemTest86 has not been run |
| PCIe error registers | Clean on both ends |
