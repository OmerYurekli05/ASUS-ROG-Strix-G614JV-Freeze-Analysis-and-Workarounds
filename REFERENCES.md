# References

Measurements made by others belong to their own laptops; they are not repeated here.

## GitHub work used directly

| Source | What it contains | Used in |
|---|---|---|
| [Victor0C / asus-rog-strix-g16-g614jv-freeze](https://github.com/Victor0C/asus-rog-strix-g16-g614jv-freeze) | Same model. Tests with clean Windows, an Ubuntu live USB, RAM and battery only; per-second logs | [Hypotheses](docs/hypotheses.md) |
| [lucas-zimerman / Asus-ROG-Strix-freeze-repository](https://github.com/lucas-zimerman/Asus-ROG-Strix-freeze-repository) | Problem archive for a similar model (G614JI) | [Hypotheses](docs/hypotheses.md) |
| [Same repository, issue 3](https://github.com/lucas-zimerman/Asus-ROG-Strix-freeze-repository/issues/3) | Analysis of the EC firmware, the power chain and the red LED | [BIOS and EC](bios-ec/README.md), [hypotheses](docs/hypotheses.md), [oscilloscope plan](docs/measurement-plan.md) |
| [Issue 1](https://github.com/lucas-zimerman/Asus-ROG-Strix-freeze-repository/issues/1), [issue 2](https://github.com/lucas-zimerman/Asus-ROG-Strix-freeze-repository/issues/2) | Reports from other users | Background |

## Websites mentioned in those repositories

| Source | Used in |
|---|---|
| [Lucas's freeze video (YouTube)](https://www.youtube.com/watch?v=O6h2OYRp0qM) | Background |
| [ROG Forum: G614JV, BIOS 334 and freezes](https://rog-forum.asus.com/t5/rog-strix-series/g614jv-bios-334-acpi-firmware-bug-causing-system-freezes/td-p/1157154) * | Background |
| [ROG Forum: G16, orange LED and freezes](https://rog-forum.asus.com/t5/gaming-notebooks/g16-battery-indicator-flashing-orange-and-system-freezing/td-p/1017434) * | Background |
| [ROG Forum: G614JI, random freeze](https://rog-forum.asus.com/t5/rog-strix-series/rog-strix-g16-g614ji-random-freeze/td-p/955097) * | Background |
| [ROG Forum: G814JI, blinking LED and freezes](https://rog-forum.asus.com/t5/gaming-notebooks/asus-rog-strix-g814ji-keeps-on-freezing-with-blinking-orange/td-p/1005261) * | Background |
| [ASUS: G614JV BIOS downloads](https://www.asus.com/supportonly/g614jv/helpdesk_bios/) | [BIOS and EC](bios-ec/README.md) |

## Similar reports found during the research

These are not confirmed to be the same fault.

| Source | Used in |
|---|---|
| [Reddit: G614JV, crashes and a blinking battery LED](https://www.reddit.com/r/ASUSROG/comments/1i1ei08/strix_g614jv_crashing_orange_blinking_battery/) * | Background |
| [Reddit: G614JV, freeze and blinking](https://www.reddit.com/r/ASUS/comments/1h5467i/asus_rog_strix_g16_614jv_freeze_and_blinking/) * | Background |
| [G-Helper issue 4405: G614JV, sudden shutdown while gaming](https://github.com/seerge/g-helper/issues/4405) | Background |
| [ROG Forum: burnt G16 motherboard](https://rog-forum.asus.com/t5/gaming-notebooks/motherboard-burnt-issue-on-rog-strix-g16/td-p/1133596) * | [Motherboard photo](docs/photo-and-video.md) |
| [Digital Citizen: G16 motherboard short circuit](https://www.digitalcitizen.life/asus-waives-1100-rog-strix-g16-motherboard-repair-fee-after-short-circuit-issue/) * | [Motherboard photo](docs/photo-and-video.md) |

\* This site blocks automated link checks, so open the link by hand to check it.

## Technical documentation

| Source | Used in |
|---|---|
| [Linux: intel_idle driver](https://www.kernel.org/doc/html/latest/admin-guide/pm/intel_idle.html) | [Ubuntu CPU idle limit](ubuntu/cpu-idle/README.md) |
| [Linux: CPU idle states](https://docs.kernel.org/admin-guide/pm/cpuidle.html) | [Ubuntu CPU idle limit](ubuntu/cpu-idle/README.md) |
| [Microsoft: processor power management options](https://learn.microsoft.com/en-us/windows-hardware/customize/power-settings/configure-processor-power-management-options) | [Windows CPU idle limit](windows/cpu-idle/README.md) |
| [Microsoft: powercfg commands](https://learn.microsoft.com/en-us/windows-hardware/design/device-experiences/powercfg-command-line-options) | [Windows CPU idle limit](windows/cpu-idle/README.md) |

## Tools

| Source | Used in |
|---|---|
| [REA](https://github.com/morluto/rea), [Ghidra](https://github.com/NationalSecurityAgency/ghidra) | [BIOS and EC](bios-ec/README.md) |
| [G-Helper](https://github.com/seerge/g-helper) | Power and fan settings of the laptop |
