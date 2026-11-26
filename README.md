# BlueGamepad TTGO Minecraft build

This repository stores the TTGO T-Display input patch and a reproducible GitHub Actions build for the original ESP32.

## How the build works

Each workflow run checks out the public upstream project `eolvera85/BlueGamepad`, applies `apply_ttgo_minecraft.ps1`, adds the local NimBLE header fixes, and builds using Espressif's official `espressif/idf` Docker images.

The current matrix tests ESP-IDF 4.4, 5.0 and 5.1. A successful job publishes a downloadable artifact containing the application binary, bootloader, partition table, and available flashing arguments. Failed jobs upload their build logs.

Open **Actions** to view runs and download artifacts. A successful compile does not by itself prove Bluetooth pairing or controller behavior on the physical TTGO board; hardware testing is still required.

## TTGO input map

- Joystick X/Y: GPIO32 / GPIO33
- Joystick click: GPIO25 (Sprint)
- Onboard GPIO0 button: Jump / A
- Onboard GPIO35 button: toggle movement / camera stick mode
- GPIO12: Mine / ZR
- GPIO15: Place / ZL
- GPIO17: Inventory / X
- GPIO22: Previous hotbar item / L
- GPIO21: Next hotbar item / R

Keep the joystick centered during startup calibration. GPIO0 is the ESP32 BOOT pin. GPIO12 and GPIO15 are strapping pins, so attached wiring must not force an invalid boot level.
