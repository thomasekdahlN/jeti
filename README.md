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

**All the apps can be installed and updated directly from Jeti Studio.** Add the address of this repository once, and the apps appear in Jeti Studio's app list. You don't need to copy any files by hand.

**[How to install with Jeti Studio ↓](#-install-with-jeti-studio)**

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

All 211 voice files are in the [`sound/`](sound) folder. Download them as [jeti-sounds.zip](jeti-sounds.zip) to use them in your own alarms, without installing any app.

## 🧰 Smaller helpers

### [Speed warning](docs/speedwar.md)

Tells you by voice, message and vibration when you fly too fast or too slow, so you can keep your eyes on the model. You set four speeds: over speed, minimum safe speed, stall speed and take-off speed. The low-speed warnings stay quiet on the ground before take-off, and every warning can be turned off. It needs a speed sensor, and you choose the sounds yourself.

<a href="docs/speedwar.md"><img src="speedwar/docs/setup.jpg" alt="Speed warning setup" width="320"></a>

**[Read more: warnings and setup →](docs/speedwar.md)**

### [Full Stop](docs/fullstop.md)

Protects against stopping the engine by touching a switch in flight. It makes a stop signal that you can only trigger when the throttle is at idle, and raising the throttle cancels it. It works with both normal and momentary switches. Test it on the ground with the engine off before you use it.

<a href="docs/fullstop.md"><img src="fullstopp/docs/setup.jpg" alt="Full Stop setup" width="320"></a>

**[Read more: how it works and setup →](docs/fullstop.md)**

### [SensorList](docs/senslist.md)

Shows all telemetry sensors on the transmitter with their values, and saves them to files. Use it when your turbine or ECU converter is missing in the turbine app: send us the files, and we can add support without you writing any code. It only reads telemetry, and you can remove it afterwards.

<a href="docs/senslist.md"><img src="senslist/docs/setup.jpg" alt="SensorList showing sensors and values" width="320"></a>

**[Read more: how to send us your turbine data →](docs/senslist.md)**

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

Jeti Studio can install and update all five apps directly from this repository. It copies everything an app needs, including the sounds and the engine, turbine and battery files:

1. Open Jeti Studio and go to **File → Configuration**, to the list of app sources.
2. Add this on a **new line** below the existing address:

   ```text
   https://thomasekdahln.github.io/jeti/Apps.json
   ```

3. Connect the transmitter and open the list of Lua apps. The apps from this repository are at the bottom of the list.
4. Install the app you want, then add it on the transmitter under Applications → User Applications.

You only add the address once. New versions then show up in the same list.

ECU Turbine Telemetry is also in Jeti's own app list, without adding any address. You can also copy the files by hand, see the page for each app.
