# What the photo and video show

## Freeze video (2026-04-20, Ubuntu)

![The red LED blinking](images/red-led.gif)

![LED off and on](images/led-off-on.jpg)

| Measurement | Result |
|---|---|
| Video length | about 20 s |
| Red LED | blinks without a break from 0 to 17.3 s |
| Blink period | about 0.52 s (0.26 s on, 0.26 s off) |
| White power LED | always on |
| Screen | does not move |
| Power button | the laptop turns off at about 17.5 s |

**What follows:** the speed matches the "charge fault" LED pattern in the EC firmware ([details](../bios-ec/README.md)).

**What does not follow:** the laptop was already frozen when the video began. The video does not show whether the LED started at the same moment as the freeze, or whether the charger was connected.

Measurement script: [measure_led.py](measure_led.py). It is tuned to this video; another video needs a different region and colour limits. It needs `numpy`, `scipy` and `ffmpeg`.

```bash
mkdir -p temp && ffprobe -v error -select_streams v -show_entries frame=best_effort_timestamp_time -of default=nk=1:nw=1 video.mp4 > temp/ts.txt
python3 measure_led.py video.mp4 temp
```

## Motherboard photo

![Motherboard regions](images/motherboard-regions.jpg)

| No | Region | How certain? |
|---|---|---|
| 1 | Battery cable | Certain, it is printed on the cable |
| 2 | Charging circuit | Likely, from the parts and the distance to the battery |
| 3 | Power input | Likely, from the order of the ports |
| 4 | Power converter coils | It is not known which rail they feed |
| 5 | Area around the fan | Burn damage near here has been reported online |
| 6 | CPU, GPU and their power circuits | Certain, under the heatsink |

No clear burn mark is visible. That does not prove the board is healthy: the areas under the heatsink and the fans cannot be seen.

QR codes and labels are covered for privacy.
