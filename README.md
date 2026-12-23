# STM32 Desk Cube

A small battery-powered clock, timer and desk toy. I designed the circuit board in Altium around an STM32L476, and the case in SolidWorks.

![Screen, circuit board and battery stacked up](docs/screenshots/PCB2%20Mockup%20A.png)

[Read the full write-up on my portfolio](https://john-a-chen.github.io/projects/john-stm.html)

**Status:** the board has been made, but the first order came with the wrong parts, so it has not been powered up yet. There is no firmware yet.

## What is in it

- 1.69 inch ST7789V2 screen
- STM32L476 microcontroller
- USB-C charging for a single lithium battery, with a 3.3 V regulator
- Motion sensor, buttons, buzzer and vibration motor

## Open the files

| To see | Open |
| --- | --- |
| The board in Altium | `hardware/pcb/altium/John STM.PrjPcb` |
| Schematics and layout without Altium | `hardware/pcb/exports/John STM.pdf` |
| Parts list | `hardware/pcb/exports/John STM.xlsx` |
| Case in SolidWorks | `hardware/enclosure/solidworks/` |
| Case as STEP or DXF | `hardware/enclosure/exports/` |

The schematic is split into three sheets: power, microcontroller and peripherals.

```text
docs/         notes and screenshots
hardware/
  pcb/        Altium project and exports
  enclosure/  case CAD and exports
  parts/      screen, battery, buzzer and motor models
```

Edit the files in `altium/` and `solidworks/`. Everything in an `exports/` folder is generated from them.

## What comes next

- Order the right parts, then power it up one section at a time, starting with 3.3 V.
- Write the firmware.
- Do impedance calculations and tidy the silkscreen.
