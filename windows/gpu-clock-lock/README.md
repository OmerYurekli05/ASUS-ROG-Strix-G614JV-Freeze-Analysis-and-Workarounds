# Windows: GPU clock lock

**Result: far fewer freezes, but not a full fix.** The owner estimates about 90% fewer: where there were 100 freezes, about 10 remain. The records show a drop of [about 79–91%](../../docs/logs.md#how-much-did-the-gpu-clock-lock-help-on-windows).

There was no freeze for the first 5.5 days. After that, 9 unclean shutdowns were recorded while the GPU was at the locked values ([logs](../../docs/logs.md)).

## How was it found?

Two short stalls captured on 2026-10-20 matched this GPU transition:

| | Idle | Full speed |
|---|---|---|
| State | P8 | P0 |
| Clock | 210 MHz | 2370 MHz |
| PCIe | gen1 | gen4 |

However, a test that forced the same transition 30 times (`gpu-transition-test.ps1`) did not cause a freeze.

## Usage

In an administrator PowerShell:

```powershell
powershell -ExecutionPolicy Bypass -File .\gpu-clock-lock.ps1
```

Undo:

```powershell
powershell -ExecutionPolicy Bypass -File .\gpu-clock-lock.ps1 -Remove
```

The values are for an RTX 4060 Laptop GPU.

**Unknown risk:** we do not know whether running the laptop this way for a long time can damage the motherboard or other parts. It was not tested. Use it at your own risk.
