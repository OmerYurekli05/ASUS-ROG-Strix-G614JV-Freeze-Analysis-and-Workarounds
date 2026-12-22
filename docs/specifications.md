# Laptop specifications

| Item | Value |
|---|---|
| Model | ASUS ROG Strix G16 G614JV (2023) |
| CPU | Intel Core i7-13650HX (Raptor Lake HX) |
| Microcode | 0x133 |
| GPU | NVIDIA GeForce RTX 4060 Laptop (10DE:28E0) + Intel UHD |
| GPU link | PCIe gen4 x8, root port `00:01.0` (8086:A70D) |
| RAM | 32 GB (16 GB original + 16 GB added later) |
| Storage | 2 NVMe SSDs (the second was added later) |
| BIOS | G614JV.334 |
| EC firmware | 0.53 |
| EC chip | ITE IT5571 (from community analysis) |
| Battery | 90.0 Wh design, 66.7 Wh measured (about 74%) |
| Windows | Windows 11 Pro |
| Ubuntu | 22.04, kernel 6.8.0-149 |
| NVIDIA driver on Ubuntu | 595.99.02 (open), updated to 595.112.07 on 2026-12-04 |
| Motherboard | Replaced twice by ASUS service, see the [board history](symptoms.md#motherboard-history) |

The EC (embedded controller) is a small control chip on the motherboard. It runs the fans, charging and LEDs independently of the CPU.
