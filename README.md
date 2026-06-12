# John STM

Compact STM32L476-based hardware project with Altium PCB design files, enclosure CAD, mechanical parts, and generated manufacturing/reference exports.

## Repository Layout

```text
docs/
  pcb/                 PCB notes and links to generated board outputs
  enclosure/           Enclosure documentation notes
  parts/               Part and module documentation notes
hardware/
  pcb/
    altium/            Altium project source files
    exports/           Generated PCB reference/manufacturing exports
  enclosure/
    solidworks/        Editable enclosure CAD
    exports/           STEP/DXF enclosure exports
  parts/
    actuators/         Buzzer and haptic motor CAD
    batteries/         LiPo battery CAD
    display-1-69-st7789v2/
                       Display module vendor snapshot
```

## Open The PCB Project

Open the Altium project from:

```text
hardware/pcb/altium/John STM.PrjPcb
```

The design is organised as a flat multi-sheet project with separate schematic sheets for power, MCU, and peripherals.

## Current Reference Outputs

- PCB PDF: `hardware/pcb/exports/John STM.pdf`
- BOM spreadsheet: `hardware/pcb/exports/John STM.xlsx`
- PCB fabrication/export archives: `hardware/pcb/exports/jj1.zip` and `hardware/pcb/exports/jj1(1).zip`
- Enclosure STEP exports: `hardware/enclosure/exports/`

## Notes For Contributors

- Treat `hardware/pcb/altium/` and `hardware/enclosure/solidworks/` as the editable source areas.
- Treat `hardware/pcb/exports/` and `hardware/enclosure/exports/` as generated or handoff outputs.
- Altium `Project Outputs`, `History`, and `__Previews` folders are ignored by Git.
