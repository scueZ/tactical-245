# Tactical 245 — Custom Garmin Forerunner 245 Watch Face

![Tactical 245 Watch Face](assets/watchface.jpg)

A clean, battery-friendly Monkey C watch face for the **Garmin Forerunner 245 (non-music)** (`fr245`).

## Features
- **Top-left**: Bluetooth indicator (dims when disconnected), notification count, and `DAY, MON DD` date
- **Top-right**: Curved battery bezel arc, lightning icon, and `XX/100` battery readout (turns orange-red ≤ 20%)
- **Center-left**: Large time (follows your watch's 12h/24h setting; no seconds to save battery) + curved `MOVE!` chevron bar
- **Center-right**: Daily distance (km/mi per watch setting) + real 7-day distance history graph
- **Bottom**: Footprints icon + step count

## Build & Run on macOS

1. **Install Garmin Connect IQ SDK Manager**
   - Download from Garmin: https://developer.garmin.com/connect-iq/sdk/
   - Open SDK Manager, download the latest **Connect IQ SDK**, and under **Devices** install **Forerunner 245**.
2. **Generate a developer key** (one-time):
   ```bash
   openssl genrsa -out developer_key.pem 4096
   openssl pkcs8 -topk8 -inform PEM -outform DER -in developer_key.pem -out developer_key.der -nocrypt
   ```
3. **Compile for Forerunner 245**:
   ```bash
   monkeyc -d fr245 -f monkey.jungle -o bin/Tactical245.prg -y developer_key.der
   ```
4. **Preview in the Simulator**:
   ```bash
   connectiq &
   monkeydo bin/Tactical245.prg fr245
   ```
5. **Sideload to your Forerunner 245**:
   - Connect your watch to your Mac via USB.
   - Copy `bin/Tactical245.prg` into `GARMIN/APPS/` on the watch.
   - Eject safely and select **Tactical 245** in your watch's Watch Face menu.
