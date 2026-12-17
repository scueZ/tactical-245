# Garmin Forerunner 245 Watch Faces

Custom, battery-friendly Monkey C watch faces for the **Garmin Forerunner 245 (non-music)** (`fr245`).

---

## 1. Tactical Arc (`tactical-arc/`)

| Forerunner 245 Build | Design Concept |
| :---: | :---: |
| ![Tactical Arc FR245 Preview](assets/tactical-arc-preview.png) | ![Tactical Arc Concept](assets/watchface-concept-final.png) |

A symmetrical, high-contrast tactical watch face featuring slimmer curved bezel gauges, custom DIN Condensed bitmap fonts, and a 7-day distance trend graph.

### Features & Layout
- **Top status row**: Bluetooth connectivity indicator + notification envelope and count
- **Date & battery row**: Split row with `DAY, MON DD` date on the left and `XX/100` battery readout on the right (turns orange-red ≤ 20%)
- **Center**: Large, bold centered time (follows your watch's 12h/24h setting; no seconds to save battery)
- **Left bezel gauge**: Bottom-to-top step-goal progress arc + `MOVE!` inactivity chevrons
- **Right bezel gauge**: Top-to-bottom draining battery arc (turns orange-red ≤ 20%)
- **Bottom-left**: Footprints icon + daily step count
- **Bottom-right**: Daily distance (km/mi per watch setting) + 7-day area graph

### Build, Simulator & Sideload
1. **Compile for Forerunner 245**:
   ```bash
   monkeyc -d fr245 -f tactical-arc/monkey.jungle -o tactical-arc/bin/TacticalArc.prg -y developer_key.der -l 3 -w
   ```
2. **Preview in the Simulator**:
   ```bash
   connectiq &
   monkeydo tactical-arc/bin/TacticalArc.prg fr245
   ```
3. **Sideload to your Forerunner 245**:
   - Connect your watch to your Mac via USB.
   - Copy `tactical-arc/bin/TacticalArc.prg` into `GARMIN/APPS/` on the watch.
   - Eject safely and select **Tactical Arc** in your watch's Watch Face menu.

---

## 2. Tactical 245 (root)

![Tactical 245 Watch Face](assets/watchface.jpg)

The original tactical watch face for the **Garmin Forerunner 245 (non-music)** (`fr245`).

### Features
- **Top-left**: Bluetooth indicator (dims when disconnected), notification count, and `DAY, MON DD` date
- **Top-right**: Curved battery bezel arc, lightning icon, and `XX/100` battery readout (turns orange-red ≤ 20%)
- **Center-left**: Large time (follows your watch's 12h/24h setting; no seconds to save battery) + curved `MOVE!` chevron bar
- **Center-right**: Daily distance (km/mi per watch setting) + real 7-day distance history graph
- **Bottom**: Footprints icon + step count

### Build, Simulator & Sideload
1. **Compile for Forerunner 245**:
   ```bash
   monkeyc -d fr245 -f monkey.jungle -o bin/Tactical245.prg -y developer_key.der
   ```
2. **Preview in the Simulator**:
   ```bash
   connectiq &
   monkeydo bin/Tactical245.prg fr245
   ```
3. **Sideload to your Forerunner 245**:
   - Connect your watch to your Mac via USB.
   - Copy `bin/Tactical245.prg` into `GARMIN/APPS/` on the watch.
   - Eject safely and select **Tactical 245** in your watch's Watch Face menu.

---

## Prerequisites (macOS)

1. **Install Garmin Connect IQ SDK Manager**
   - Download from Garmin: https://developer.garmin.com/connect-iq/sdk/
   - Open SDK Manager, download the latest **Connect IQ SDK**, and under **Devices** install **Forerunner 245**.
2. **Generate a developer key** (one-time, at the repo root):
   ```bash
   openssl genrsa -out developer_key.pem 4096
   openssl pkcs8 -topk8 -inform PEM -outform DER -in developer_key.pem -out developer_key.der -nocrypt
   ```
