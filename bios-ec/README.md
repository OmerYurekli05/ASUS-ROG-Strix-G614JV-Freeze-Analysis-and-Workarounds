# BIOS and EC analysis

File examined: **BIOS 334** (`G614JVAS.334`), published by ASUS for the G614JV. It belongs to ASUS, so it is not included here. Download it from the [ASUS support page](https://www.asus.com/supportonly/g614jv/helpdesk_bios/).

```
SHA-256: c97275c5345b32f2ded69430fbb5306a63aab075765fc00febbb3c9c823b9051
```

**No modified BIOS was flashed and nothing was written to the EC.** The file was examined, and the EC log was read twice from the laptop.

## How this was done

The goal was to find the cause of a fault on the owner's own laptop.

- **Read:** the BIOS 334 file published by ASUS, the EC firmware inside it, the laptop's ACPI table (DSDT), and the header of the EC log.
- **Tools:** our own scripts, REA and Ghidra.
- **Not done:** no firmware was modified or flashed, nothing was written to the EC, and no security protection was bypassed.
- **Not included:** the BIOS file, the DSDT and copies of ASUS code. This repository contains only findings, addresses and our own tools.

Rules on reverse engineering differ by country and license. Check the ones that apply to you. This project is not affiliated with ASUS.

## Findings

| Topic | Finding | Source |
|---|---|---|
| EC firmware | 8051 code at `0x60dc9` in the BIOS file | File |
| Red LED | Blinks fast when the charge state is 8 (fault) | Code `0x16AA8` |
| Charge state | Stored at `0x86E2` | Code |
| Fault cause | 2, 3 or 4 at `0x8724`; cleared as soon as it is handled | Code `0x11A10` |
| Fault counters | Cause 2 at `0x8D2E`, cause 3 at `0x8D2F`; cause 4 is not counted | Code |
| LED speed | Toggles every 10 steps for a charge fault, every 20 for a low battery | Code; matches the video |
| Event log | In separate permanent memory, signed `%asus ec logger%` | Code and reading |

## Values read from the laptop (2026-12-22)

| Field | Value |
|---|---|
| Charge fault, cause 2 | **4** |
| Charge fault, cause 3 | 0 |
| Charge state | 6, battery at 100%, charger connected |
| Written between the two reads | 0 bytes |

## What does it mean?

- The EC has recorded at least 4 charge faults. **It is not proven that they happened during the freezes**, because the counter has no dates.
- There were more than 4 freezes. Either not every freeze raises the counter, or it was reset at some point.
- The counter stores no voltage or current. It does not show the cause on its own.
- The duration of the 30-step countdown behind the fault is unknown. One analysis reads it as about 1 second.

## Tools

- [analysis](analysis): scripts that turn the EC code into readable instructions
- [reader](reader): reads the EC log from the laptop
