# Ubuntu: CPU idle limit

**Result: looks solved for now, and the most effective workaround so far.** No freeze of the same type happened from 2026-11-22 to 2026-12-22 (about 97 hours). Before that it froze four times in one day. It is not proven to be a permanent fix.

## How was it found?

1. The freezes continued with the GPU clock lock and the PCIe settings enabled.
2. The per-second log was normal until the last line, with the CPU idle.
3. There was no kernel error, no lockup warning and no response to SysRq. This looks more like the CPU stopping completely than a driver error.
4. The freezes happened at idle, where the CPU enters its deepest sleep state (C3).
5. Deep sleep was turned off and only C1 was kept. The freezes stopped.

The other two workarounds are still enabled, and the NVIDIA driver was updated on 2026-12-04. Their effect cannot be excluded.

## Usage

```bash
sudo bash limit-cstates.sh
```

Show the status:

```bash
bash limit-cstates.sh --status
```

Undo:

```bash
sudo bash limit-cstates.sh --undo
```

The script adds `intel_idle.max_cstate=1` to GRUB and applies the limit immediately.

**Cost:** the CPU runs hotter at idle and the battery drains faster.

**Unknown risk:** we do not know whether running the laptop this way for a long time can damage the motherboard or other parts. It was not tested. Use it at your own risk.
