# Hypotheses

**None of these are proven.** No voltage was measured during a freeze. The percentages are the opinion of an AI model (GPT-6.3 Astra) that was given the collected data. They are not measurements.

| Rank | Possible starting point | Estimate | Supported by | Weak point |
|---|---|---|---|---|
| 1 | Shared power circuit on the motherboard | 38% | Explains the freeze and the red LED together | No voltage was measured |
| 2 | CPU power supply, or the CPU | 25% | The freezes stopped on Ubuntu after the idle limit | Does not explain the red LED alone |
| 3 | Intel platform firmware or power sequencing | 15% | Happens on both operating systems | Freezes without the deepest sleep state were reported on the same model |
| 4 | Charger chip or battery connection | 12% | Red LED, 4 recorded charge faults | It can also freeze without the LED and on battery |
| 5 | NVIDIA GPU or PCIe | 6% | Short stalls matched the speed change | It also froze with the clock lock on |
| 6 | RAM and other | 4% | – | Freezes with different RAM were reported on the same model |

## Why the first hypothesis leads

1. The CPU stops during a freeze, but the EC, the fans and the LEDs keep working.
2. According to Lucas Zimerman's analysis, the red LED turns on when the EC loses contact with the battery and charger bus. A plain CPU lockup would not cause that.
3. A short power disturbance could affect both at once.

## What the board history adds

The freeze did not exist on the original board. It began after the first replacement and continued on the third board ([history](symptoms.md#motherboard-history)). One bad board is therefore a weaker explanation. A shared weakness of the replacement boards, or another part connected to them, remains possible. The percentages were given before this detail was known.
