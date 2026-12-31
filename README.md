<div align="center">

<img src="assets/banner.svg" alt="Jeti telemetry dashboards" width="100%">

<p>
  <img alt="Lua 5.3" src="https://img.shields.io/badge/Lua-5.3-2C2D72?style=for-the-badge&logo=lua&logoColor=white">
  <img alt="Jeti DC/DS" src="https://img.shields.io/badge/Jeti-DC%20%2F%20DS-0ea5e9?style=for-the-badge">
  <img alt="Silent cockpit" src="https://img.shields.io/badge/Cockpit-Silent-111827?style=for-the-badge">
  <img alt="MIT license" src="https://img.shields.io/badge/License-MIT-22c55e?style=for-the-badge">
</p>

</div>

Engine monitoring apps for Jeti DC/DS transmitters. They follow the **silent cockpit** principle: no sound, vibration or message while everything is normal, so when an app speaks, it matters.

## ✈️ The apps

### [ECU Turbine Telemetry](docs/ecu.md)

Live turbine dashboard and alarms for RPM, EGT, fuel, voltages and ECU status. Supports many ECU converters and turbines.

<a href="docs/ecu.md"><img src="assets/ecu-demo.gif" alt="ECU Turbine Telemetry during a simulated flight" width="420"></a>

**[Read more: features, setup and supported turbines →](docs/ecu.md)** Is your turbine missing? [Send us its data](docs/senslist.md).

### [Radial Dashboard](docs/radial.md)

Temperature of every cylinder and RPM for radial engines with 1 to 7 cylinders. The default limits are for the Moki S 250.

<a href="docs/radial.md"><img src="assets/radial-demo.gif" alt="Radial Dashboard during a simulated flight" width="420"></a>

**[Read more: alarms, setup and limits →](docs/radial.md)**

## 📥 Install with Jeti Studio

Jeti Studio can install and update the apps directly from this repository:

1. Open Jeti Studio and go to **File → Configuration**, to the list of app sources.
2. Add this on a **new line** below the existing address:

   ```text
   https://thomasekdahln.github.io/jeti-ecu-telemetry-dashboard/Apps.json
   ```

3. Connect the transmitter and open the list of Lua apps. The apps from this repository are at the bottom of the list.
4. Install the app you want, then add it on the transmitter under Applications → User Applications.

You can also copy the files by hand, see the page for each app.

## 🔧 For developers

The Lua sources are in the repository root, and each app has a folder with its sounds and settings. Read [AGENTS.md](AGENTS.md) before changing code, and the [technical reference](docs/ecu.md#-technical-reference) for how the turbine app works.

To publish a new version:

1. Raise the version in the `.lua` file and in `Apps.csv`.
2. Compile the changed `.lua` files, including those in `ecu/lib/`, to `.lc` with Jeti Studio.
3. Run `python3 make_apps_json.py`. It writes `Apps.json` with the address, size and checksum of every file. It stops if a compiled file is missing or older than its source.
4. Commit and push `Apps.json` **together with** the `.lc` files and everything else that changed. Jeti Studio compares checksums, so they must match.

GitHub Pages must be turned on once: **Settings → Pages → Deploy from a branch → master → / (root)**.

For Jeti's own app list, `pack_for_jeti_appstore.sh` builds the archive to send to Jeti.
