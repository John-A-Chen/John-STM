# STM32 Desk Cube

A battery-powered desk clock, timer and toy in a 60 mm cube. Turn it over to change what it does. The circuit boards are designed in Altium and the case in SolidWorks.

![Front and back of the third board, to scale](docs/images/board.svg)

**Status:** the third board is designed and routed, but hasn't been ordered or powered. The firmware runs in a simulator, but not on a real board yet.

[Write-up](https://john-a-chen.github.io/projects/john-stm.html) · [Summary (PDF)](docs/Desk%20Cube%20Board%203.pdf) · [Parts list](docs/parts-list.csv)

## The third board

![How power and signals move through the cube](docs/images/block-diagram.svg)

- STM32U575 microcontroller
- 2.16 inch square touchscreen, 480 × 480
- Charges on a MagSafe dock or over USB-C, which also loads code
- 2000 mAh battery, with an AXP2101 for charging, battery level and 3.3 V
- Motion sensor, speaker, buzzer, vibration motor and three buttons
- Clock chip with its own crystal
- 45 × 45 mm, four layers, 132 parts

| Schematics | |
| --- | --- |
| [Microcontroller and USB-C](docs/images/schematic-mcu.svg) | [Power](docs/images/schematic-power.svg) |
| [Screen](docs/images/schematic-screen.svg) | [Motion, sound, clock and buttons](docs/images/schematic-peripherals.svg) |

Wires and traces are coloured by job: red for 3.3 V, greens for power in, cyan for the screen, orange for buttons. Altium's rule check finds no shorts, clearance faults or missing connections. An LTspice simulation showed that plugging in USB could pull its voltage down to about 2 V, so two parts were added to turn the power on slowly.

![Top and bottom copper](docs/images/board-3-routed.png)

## Firmware

The same C code runs in a Windows simulator and on the STM32U575. The STM32 version can also run without a board, in [Renode](https://renode.io), with the screen and sensors simulated around it.

1. Install STM32CubeIDE and the Visual Studio C++ build tools.
2. Run `firmware/get-packages.ps1` once.
3. Open `firmware/Quick simulator.cmd` or `firmware/STM32 simulator.cmd`. The first run builds it.

## The boards so far

| Board | What happened |
| --- | --- |
| 1, May 2026 | Buttons down one side made it wider than the screen |
| 2, June 2026 | Made, but the order had wrong parts, and a review later found wiring faults. [What went wrong](docs/log.html) |
| 3, December 2026 | New screen, charging and microcontroller. Routed, not ordered |

## Open the files

| To see | Open |
| --- | --- |
| Board 3 in Altium | `hardware/pcb/altium-board3/Desk Cube Board 3.PrjPcb`, then `John.PcbDoc` |
| Firmware in STM32CubeIDE | File > Open Projects from File System, then pick `firmware/` |
| Pins in STM32CubeMX | `firmware/desk_cube.ioc` |
| Board 3 documents | Download the repo and open `docs/index.html` in a browser |
| USB and dock simulations | `hardware/simulation/usb-dock-switchover/`, in LTspice |
| Board 2 in Altium | `hardware/pcb/altium/John STM.PrjPcb` |
| Board 2 without Altium | [Schematics and layout](hardware/pcb/exports/John%20STM.pdf), [parts list](hardware/pcb/exports/John%20STM.xlsx) |
| Case for board 2 | `hardware/enclosure/solidworks/`, or `exports/` for STEP and DXF |

```text
docs/             documents, pictures and board 2 factory files
hardware/
  pcb/            Altium projects and exports
  simulation/     LTspice circuits
  enclosure/      case CAD and exports
  parts/          screen, battery, buzzer and motor models
```

Edit the files in the Altium and `solidworks/` folders. Everything in an `exports/` folder is generated from them.

## What comes next

- Buy the screen and check its cable against the board.
- Choose a real part number for every resistor and capacitor.
- Look over the routing and labels, then order the board.
- Power it up one circuit at a time, then write the firmware.
- Design the new case.

Board 3 was routed partly by hand. Scripts drew the sheets, finished the routing and placed the labels. They’re in `hardware/pcb/altium-board3/scripts/`.
