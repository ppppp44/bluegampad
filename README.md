# BlueGamepad TTGO Minecraft build

ESP-IDF project adapted for a TTGO T-Display (original ESP32) as a Nintendo Switch-style Bluetooth controller for Minecraft.

This repository contains the TTGO patch overlay and a GitHub Actions workflow. The workflow checks out the upstream BlueGamepad source, overlays the TTGO-specific changes, and tests a small ESP-IDF version matrix.

See `.github/workflows/esp-idf-build.yml` for the build workflow and `patches/` for the source overrides.
