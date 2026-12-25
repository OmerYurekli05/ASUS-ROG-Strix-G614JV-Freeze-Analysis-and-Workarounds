# ASUS ROG Strix G16 G614JV: freeze analysis and workarounds

> **The problem is not solved.** These settings are temporary workarounds, not a permanent fix. On Ubuntu the CPU idle limit looks like it has solved the freezes for now. On Windows they are rarer with the GPU clock lock, but they continue: the last two were on 24 and 25 December 2026. The root cause is not proven.

## The problem

The screen stays frozen, the keys do not respond, and only the power button turns the laptop off. It mostly happens at idle. The battery LED usually blinks red and fast.

![The red LED blinking during a freeze](docs/images/red-led.gif)

## Motherboard history

- The freeze **did not exist on the original motherboard**. That board was replaced for a different reason: it burned out.
- The freezes began after the first replacement. The main fault then was a GPU that did not work, so the board was **replaced a second time**.
- The freezes have continued on the third board for about a year. ASUS service did not solve the problem, so the laptop was not sent in for warranty service again.

## The laptop

| Part | Details |
|---|---|
| CPU | Intel Core i7-13650HX |
| GPU | NVIDIA RTX 4060 Laptop + Intel UHD |
| RAM | 32 GB |
| BIOS / EC | 334 / 0.53 |
| Systems | Windows 11, Ubuntu 22.04 |

Full list: [specifications](docs/specifications.md)

## What was tried, and what happened?

| System | Attempt | Result |
|---|---|---|
| Ubuntu | [GPU clock lock](ubuntu/gpu-clock-lock/README.md) | Not enough on its own |
| Ubuntu | [PCIe and NVIDIA power saving](ubuntu/pcie-power/README.md) | Not enough on its own |
| Ubuntu | [**CPU idle limit**](ubuntu/cpu-idle/README.md) | **Looks solved for now:** no freeze of the same type for a month (about 97 hours) |
| Windows | [**GPU clock lock**](windows/gpu-clock-lock/README.md) | **About 90% fewer freezes** (owner's estimate; the records show [about 79–91%](docs/logs.md#how-much-did-the-gpu-clock-lock-help-on-windows)). Does not stop them completely |
| Windows | [`IDLESTATEMAX`](windows/cpu-idle/README.md) | The setting had no effect |
| Windows | [`IDLEDISABLE` alone](windows/cpu-idle/README.md) (old method) | **Too hot:** 95 °C. Do not use it |
| Windows | [**Protection mode**](windows/protection-mode/README.md): `IDLEDISABLE` with turbo off (new, experimental) | 66 °C at most in a 10-minute test. **Effect on the freezes not known yet** |
| Windows | [Intel display settings](windows/display/README.md) | Not shown to help |

## Before you use anything

> **We do not know whether these workarounds can damage the motherboard or other parts in the long term.** They keep the CPU and GPU in higher power states, so the laptop uses more power and runs hotter. Long-term effects were not tested. Use them at your own risk.

- The scripts were written for this laptop. Check the values on any other model.
- Every page explains how to undo its change.
- The laptop runs hotter and the battery drains faster.
- Try one setting at a time.
- See [how the scripts were tested](docs/testing.md).

## Findings and hypotheses

- [Symptoms and motherboard history](docs/symptoms.md)
- [What the photo and video show](docs/photo-and-video.md)
- [What the logs show](docs/logs.md)
- [BIOS and EC analysis](bios-ec/README.md)
- [Hypotheses](docs/hypotheses.md)
- [Measurement plan](docs/measurement-plan.md)

## Logging tools

- [Ubuntu freeze logger](ubuntu/logging/README.md)
- [Windows freeze logger](windows/logging/README.md)
- [Windows event log reader](windows/event-log/README.md)
- [EC log reader](bios-ec/reader/README.md)

## References and license

All repositories and websites used: [REFERENCES.md](REFERENCES.md)

| Part | License |
|---|---|
| Code, data and the commands in the documents | [MIT](LICENSE) |
| Documents and images | [CC BY 4.0](LICENSE-DOCS) |
| Everything in `bios-ec/reader` | [GPL-2.0](bios-ec/reader/COPYING) |

The BIOS file belongs to ASUS and is not included.

### Please link back

**If you use this work, please link to this repository.** For the documents and images, CC BY 4.0 requires you to give credit, link to the license and say if you made changes. For the code, the link is a request; the MIT license requires you to keep the copyright and license notice.

You can use this text:

> Based on "ASUS ROG Strix G16 G614JV: freeze analysis and workarounds" by OmerYurekli05, https://github.com/OmerYurekli05/ASUS-ROG-Strix-G614JV-Freeze-Analysis-and-Workarounds, licensed under CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/).
