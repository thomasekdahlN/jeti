<div align="center">

<img src="assets/banner.svg" alt="Jeti telemetry dashboards for turbines and radial engines, with voice alarms, battery monitoring, speed warnings, full stop and sensor list" width="100%">

<p>
  <img alt="Lua 5.3" src="https://img.shields.io/badge/Lua-5.3-2C2D72?style=for-the-badge&logo=lua&logoColor=white">
  <img alt="Jeti DC/DS" src="https://img.shields.io/badge/Jeti-DC%20%2F%20DS-0ea5e9?style=for-the-badge">
  <img alt="Silent cockpit" src="https://img.shields.io/badge/Cockpit-Silent-111827?style=for-the-badge">
  <img alt="MIT license" src="https://img.shields.io/badge/License-MIT-22c55e?style=for-the-badge">
</p>

</div>

Engine monitoring apps for Jeti DC/DS transmitters. They follow the **silent cockpit** principle: no sound, vibration or message while everything is normal, so when an app speaks, it matters.

**[Install with Jeti Studio ↓](#-install-with-jeti-studio)**

## ✈️ The apps

### [ECU Turbine Telemetry](docs/ecu.md)

Live turbine dashboard and alarms for RPM, EGT, fuel, ECU battery, pump voltage and ECU status. Supports many ECU converters and turbines.

<a href="docs/ecu.md"><img src="assets/ecu-demo.gif" alt="ECU Turbine Telemetry during a simulated flight" width="420"></a>

**[Read more: features, setup and supported turbines →](docs/ecu.md)** Is your turbine missing? [Send us its data](docs/senslist.md).

### [Radial Dashboard](docs/radial.md)

Temperature of every cylinder, RPM and ignition battery for radial engines with 1 to 9 cylinders. Pick your engine from the list: Moki, UMS, Saito, Seidel, NGH, O.S. or other.

<a href="docs/radial.md"><img src="assets/radial-demo.gif" alt="Radial Dashboard during a simulated flight" width="420"></a>

**[Read more: alarms, setup and engines →](docs/radial.md)**

## 🔊 Only the sounds?

All 208 voice files are in the [`sound/`](sound) folder. Download them as [jeti-sounds.zip](jeti-sounds.zip) to use them in your own alarms, without installing any app.

## 🧰 Smaller helpers

| App | What it does | Read more |
| :--- | :--- | :--- |
| Speed warning | Voice and vibration for over speed, minimum safe speed, stall speed and take-off speed | [docs/speedwar.md](docs/speedwar.md) |
| Full Stop | A stop signal for the engine that only works with the throttle at idle | [docs/fullstop.md](docs/fullstop.md) |
| SensorList | Shows and saves all telemetry sensors, to get a new turbine supported | [docs/senslist.md](docs/senslist.md) |

<p align="center">
  <a href="docs/speedwar.md"><img src="speedwar/docs/setup.jpg" alt="Speed warning setup" width="260"></a>
  <a href="docs/fullstop.md"><img src="fullstopp/docs/setup.jpg" alt="Full Stop setup" width="260"></a>
  <a href="docs/senslist.md"><img src="senslist/docs/setup.jpg" alt="SensorList" width="260"></a>
</p>

## 🔧 For developers

This repository holds several apps, laid out like the `Apps/` folder on the transmitter:

| App | Code | Settings and shop text | Documentation |
| :--- | :--- | :--- | :--- |
| ECU Turbine Telemetry | `ecu.lua`, `ecu_16.lua` (low memory) | `ecu/` | [docs/ecu.md](docs/ecu.md) |
| Radial Dashboard | `radial.lua` | `radial/` | [docs/radial.md](docs/radial.md) |
| Speed warning | `speedwar.lua` | `speedwar/` | [docs/speedwar.md](docs/speedwar.md) |
| Full Stop | `fullstopp.lua` | `fullstopp/` | [docs/fullstop.md](docs/fullstop.md) |
| SensorList | `senslist.lua` | `senslist/` | [docs/senslist.md](docs/senslist.md) |

The apps share two folders, and new apps can use them too:

- `batt/`: battery types, with the voltages for full, low and empty
- `sound/`: all voice files. The file name says what is spoken

Read [AGENTS.md](AGENTS.md) before changing code, and the [technical reference](docs/ecu.md#-technical-reference) for how the turbine app works.

To add an app:

1. Put `<app>.lua` in the root and its files in `<app>/`, with the shop text in `<app>/docs/en.html`.
2. Add a line to `Apps.csv`. List `batt` and `sound` too if the app uses them. `make_apps_json.py` then includes the app.
3. Write `docs/<app>.md` and add the app to this page.
4. If it also goes to Jeti's own app list, add it to `pack_for_jeti_appstore.sh`.

To publish a new version:

1. Raise the version in the `.lua` file and in `Apps.csv`.
2. Compile the changed `.lua` files, including those in `ecu/lib/`, to `.lc`. On a Mac or PC you can use [jeti-lc](https://github.com/davidmcq137/JetiLuaTest#jeti-lc-making-lc-files), an independent tool.
3. Run `python3 make_apps_json.py`. It writes `Apps.json` with the address, size and checksum of every file. It stops if a compiled file is missing or older than its source.
4. Commit and push `Apps.json` **together with** the `.lc` files and everything else that changed. Jeti Studio compares checksums, so they must match.

If a sound changed, also run `python3 make_apps_json.py --sounds` to update `jeti-sounds.zip`. Test with `lua tests/ecu_test.lua`, `lua tests/radial_test.lua` and `lua tests/tools_test.lua`.

GitHub Pages must be turned on once: **Settings → Pages → Deploy from a branch → master → / (root)**.

For Jeti's own app list, `pack_for_jeti_appstore.sh` builds the archive to send to Jeti.

## 📥 Install with Jeti Studio

Jeti Studio can install and update the apps directly from this repository:

1. Open Jeti Studio and go to **File → Configuration**, to the list of app sources.
2. Add this on a **new line** below the existing address:

   ```text
   https://thomasekdahln.github.io/jeti/Apps.json
   ```

3. Connect the transmitter and open the list of Lua apps. The apps from this repository are at the bottom of the list.
4. Install the app you want, then add it on the transmitter under Applications → User Applications.

You can also copy the files by hand, see the page for each app.
