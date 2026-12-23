# Ubuntu: GPU clock lock

**Result: not enough on its own.** The laptop froze again on 2026-11-20 and 2026-11-22 with the lock enabled.

## Why was it tried?

On Windows, short stalls matched the moment the GPU jumped from idle to full speed. The lock keeps the GPU in a fast state at idle and prevents that jump.

## Usage

```bash
sudo bash gpu-clock-lock.sh
```

Undo:

```bash
sudo bash gpu-clock-lock.sh --remove
```

The values (1000–2370 MHz, memory 8001 MHz) are for an RTX 4060 Laptop GPU. Change them for other cards.

**Cost:** the GPU draws about 15 W at idle instead of about 4 W, so the battery drains faster.

**Unknown risk:** we do not know whether running the laptop this way for a long time can damage the motherboard or other parts. It was not tested. Use it at your own risk.

## Transition test

`gpu-transition-test.sh` moves the GPU from idle to full speed 30 times and reads the PCIe errors. It can freeze the laptop, so save your work first.
