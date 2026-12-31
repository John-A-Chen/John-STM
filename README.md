# STM32 Desk Cube

A 60 mm desk clock and timer with a touchscreen, wireless charging and a speaker. Turn it over and it does something else. The circuit board is designed in Altium and the case in SolidWorks.

![The desk cube, showing the clock](docs/images/cube.jpg)

**Status:** designed and simulated, not built yet. The board is routed and every part has been chosen, but nothing has been ordered. The firmware runs in a simulator, but not on a real board.

![Upright it's a clock, on its left side a timer, on its right the settings, and on its back a drawing](docs/images/positions.jpg)

[Write-up](https://john-a-chen.github.io/projects/john-stm.html) · [Summary (PDF)](docs/Desk%20Cube%20Board%203.pdf) · [Parts list](docs/parts-list.csv) · [Parts list with prices (Excel)](hardware/bom/Desk%20Cube%20Board%203%20parts%20list.xlsx)

## The case

![Exploded view with every part named](docs/images/exploded.jpg)

Nine printed parts, held together with M2 screws. The case is 60 mm wide and tall, and 55 mm deep. The three top buttons are one printed part.

![Front, side and back to scale](docs/images/sizes.svg)

The back holds a MagSafe-style magnet ring, 56 mm across with a 46 mm hole and 1 mm thick, around a 40 mm charging coil. The wall over them is 0.9 mm.

## The board

![Front and back of the board, to scale](docs/images/board.svg)

![How power and signals move through the cube](docs/images/block-diagram.svg)

- STM32U575 microcontroller
- 2.16 inch square AMOLED touchscreen, 480 × 480, with a CO5300 driver and CST9220 touch. Espressif’s ESP-Mosaico uses the same kind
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

![Every screen](docs/images/screens.png)

The Windows simulator and the STM32U575 build use the same application code. Run the STM32 build in [Renode](https://renode.io) to simulate the screen and sensors before Board 3 bring-up.

1. Install STM32CubeIDE and the Visual Studio C++ build tools.
2. Run `firmware/get-packages.ps1` once.
3. Open `firmware/Quick simulator.cmd` or `firmware/STM32 simulator.cmd`. The first run builds it.

## Test your own screens

![The UI tester](docs/images/ui-tester.png)

The UI tester runs the cube’s real screen code on your own computer. Change a screen or drop in your own `.c` files, press Build, and it runs on a virtual cube in your browser.

1. Install Python 3.9 or newer and a C compiler:
   - **Windows:** the Visual Studio C++ build tools, and CMake or STM32CubeIDE
   - **Linux:** `sudo apt install build-essential cmake ninja-build`
   - **macOS:** `xcode-select --install`, then `brew install cmake ninja`
2. Open `firmware/UI tester.cmd`, or run `python3 firmware/tester/serve.py`.
3. Say yes if it asks to download LVGL, the graphics library. The first build takes a minute or two, and later ones a few seconds.

It works on a copy, so the project’s own screens stay as they are. Add `--project` to change them for real. It only answers your own computer, but the code you add runs with your permissions, so only build code you trust.

It’s been tested on Windows. The Linux and macOS steps haven’t been tried yet.

## The boards so far

| Board | What happened |
| --- | --- |
| 1, May 2026 | Buttons down one side made it wider than the screen |
| 2, June 2026 | Made, but the order had wrong parts, and a review later found wiring faults. [What went wrong](docs/log.html) |
| 3, December 2026 | New screen, charging, microcontroller and case. Not ordered yet |

## Open the files

| To see | Open |
| --- | --- |
| Board 3 in Altium | `hardware/pcb/altium-board3/Desk Cube Board 3.PrjPcb`, then `John.PcbDoc` |
| UI tester | `firmware/UI tester.cmd` |
| Firmware in STM32CubeIDE | File > Open Projects from File System, then pick `firmware/` |
| Pins in STM32CubeMX | `firmware/desk_cube.ioc` |
| Board 3 documents | [Documentation index](docs/index.html), [wiring reference](docs/wiring.html), [design checks](docs/checks.html) and [first power-up plan](docs/bring-up.html) |
| USB and dock simulations | `hardware/simulation/usb-dock-switchover/`, in LTspice |
| Board 2 in Altium | `hardware/pcb/altium/John STM.PrjPcb` |
| Board 2 without Altium | [Schematics and layout](hardware/pcb/exports/John%20STM.pdf), [parts list](hardware/pcb/exports/John%20STM.xlsx) |
| Case | `hardware/enclosure/solidworks/Desk Cube 60 x 55/Desk Cube 60 x 55.SLDASM`, or `hardware/enclosure/exports/` for STEP |
| Case for board 2 | `hardware/enclosure/solidworks/` |

```text
docs/             documents, pictures and board 2 factory files
hardware/
  pcb/            Altium projects and exports
  bom/            parts list with prices, and the DigiKey order file
  simulation/     LTspice circuits
  enclosure/      case CAD, exports and renders
  parts/          screen, battery, buzzer and motor models
firmware/         program, simulators and tests
```

Edit the files in the Altium and `solidworks/` folders. Everything in an `exports/` folder is generated from them.

## What comes next

- Buy the screen and check its cable fits the socket on the board.
- Find sellers for the charger and clock chips.
- Order the board and print the case.
- Follow the [first power-up plan](docs/bring-up.html). Record the board revision and actual readings. Record the firmware commit when you run it on the board.

Board 3 was routed partly by hand. Scripts drew the sheets, finished the routing and placed the labels. They’re in `hardware/pcb/altium-board3/scripts/`. The 3D model of the board includes models from the parts' makers.
