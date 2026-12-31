[← All apps](../README.md)

# ECU Turbine Telemetry

Turbine ECU monitoring, alarm handling and a live dashboard for Jeti transmitters: RPM, RPM2, EGT, ECU voltage, pump voltage, fuel and status.

<p align="center">
  <img src="../assets/ecu-demo.gif" alt="A turbine flight with an EGT alarm and fuel warnings" width="480"><br>
  <em>A simulated flight in the Jeti DC-24 emulator, from start sequence to planned stop</em>
</p>

[Quick start](#-quick-start) • [Features](#-features) • [Installation](#-installation-on-a-transmitter) • [Supported turbines](#-supported-combinations-grid) • [Request your turbine](senslist.md) • [Troubleshooting](#-errors-crashes-and-troubleshooting-on-the-transmitter) • [Technical reference](#-technical-reference)

## 🤫 Design philosophy: silent (black) cockpit

> [!TIP]
> **A warning always means something real.** In normal operation the app stays **completely silent**: no sounds, no vibration, no popups. It only asks for your attention when an actual **alarm condition** is detected, so you stay focused on flying.

This app is built around a **silent cockpit** (also called a black cockpit) principle:

- 🔇 when everything is normal, the system stays **completely silent**
- 🚨 it only asks for your attention when a real **alarm condition** is detected
- 🎯 every alert is meaningful instead of background noise

On top of that, the app is designed to **replace at least 20 separate transmitter alarm setups** (per-sensor high/low alarms for RPM, shaft RPM, EGT, ECU voltage, pump voltage, the fuel-level thresholds, the fuel-sensor fault, the ECU-offline watchdog, and every named turbine status) with a single, configurable Lua app that has a **graphical dashboard**.

Every alarm is also written to the **Jeti flight log timeline** on the model it runs on, so you can do proper **post-flight analysis** of exactly which alarms fired and when.

## 🚀 Quick start

If you want the shortest path to a working setup:

| Step | Do this |
| :---: | :--- |
| **1** | 📦 [Install the app](#-installation-on-a-transmitter) with Jeti Studio, or copy `ecu.lc` or `ecu_16.lc` to the transmitter |
| **2** | 📂 If you copy by hand: also copy the full `ecu/`, `batt/` and `sound/` folders |
| **3** | ➕ Add the ECU app from the transmitter Applications menu |
| **4** | 🎛️ Choose converter family, turbine family, turbine config, battery config, and ECU sensor |
| **5** | ✅ Verify the app starts without `Err` |
| **6** | 🐞 If it shows `Err`, open the debug console and use the log output to find the failing config or sensor mapping |

Your turbine or converter is not in the list? See [Is your turbine missing?](senslist.md) to send the developer the data needed to add it.

## ✨ Features

| | Capability |
| :---: | :--- |
| 🤫 | **Silent cockpit**: stays quiet in normal operation and only alerts on real alarm conditions |
| 📡 | Reads telemetry from a selected ECU sensor source |
| 🔀 | Maps converter-specific parameters into a common runtime format |
| 📋 | Applies turbine-specific alarm and status rules from JSON configuration files |
| 📟 | Renders dedicated telemetry windows for live turbine monitoring |
| ⏳ | Delays alarm activation during startup stabilization (30 s grace after the first full telemetry read) |
| 🔊 | Supports status-driven voice, message, and haptic alerts where available |
| 🔁 | Suppresses repeated alarms with timed cooldown behavior (30 s between repeats) |
| 🧯 | Arms low-value alarms only after a sensor has reported a real reading, so 0.0 startup values never trigger false alarms |
| 🛑 | Keeps RPM, EGT and pump low alarms quiet during planned stops (Stop, Cooling, Ready...), so a normal shutdown stays silent |
| ⛽ | Handles fuel threshold warnings and critical alerts |
| 📴 | Detects ECU offline conditions after signal loss (status, RPM or EGT stop reporting) and repeats the warning up to 5 times |
| 📈 | Logs every alarm and status change to the Jeti flight log timeline for post-flight analysis |
| ⏱️ | Shows the run time, and the minutes of fuel left once the consumption is known |
| 🧾 | Gives a flight summary after a planned stop, for example "Run 12:32 154K 790° 1.7V Fuel 87%": run time, highest RPM, EGT and pump voltage, and fuel used |
| 🔧 | Follows the pump voltage from run to run and tells you after landing if it rises, which can mean a clogged fuel filter |
| 🎚️ | Optional: warns if the turbine does not follow the throttle, and logs the throttle position with the low RPM alarm |
| ⚡ | Optional: shows the throttle position and the turbine switch in the full window, and warns if you switch the turbine off with the throttle up |
| 🪲 | Reports important faults through a shared logger to make debugging easier |

## 🧩 Feature sets

| Feature set | Target | Notes |
| :--- | :--- | :--- |
| `ecu.lua` | Jeti transmitters with more memory | Main full-featured entrypoint |
| `ecu_16.lua` | Older/lower-memory Jeti transmitters | Leaner runtime with reduced feature footprint |
| `ecu.lc` | Compiled install for newer transmitters | Compiled artifact of `ecu.lua` |
| `ecu_16.lc` | Compiled install for older transmitters | Compiled artifact of `ecu_16.lua` |

The root entrypoints above are the active scripts.

## 📡 Supported Jeti transmitters

The `HARDWARE` column in `Apps.csv` controls which transmitters are offered the ECU app in the Jeti App Store. The table below lists all known Jeti transmitter hardware codes and whether the ECU script is currently offered to them.

<details>
<summary><b>Show all Jeti transmitter hardware codes</b></summary>

| Transmitter | Code | Supported |
| :--- | :---: | :---: |
| DC-16 II (V2) | 652 | ✅ |
| DS-16 II (V2) | 653 | ✅ |
| DC-16 | 674 | ➖ |
| DS-16 | 675 | ➖ |
| DS-14 | 676 | ➖ |
| DC-14 | 677 | ➖ |
| DC-24 | 678 | ✅ |
| DS-24 | 679 | ✅ |
| DS-12 | 680 | ➖ |
| DC-14 II (V2) | 3857 | ✅ |
| DS-14 II (V2) | 3858 | ✅ |
| DC-24 (II) | 3859 | ✅ |
| DS-24 (II) | 3860 | ✅ |
| DC-16 II (V2) | 3861 | ✅ |
| DS-16 II (V2) | 3862 | ✅ |
| DC-14 II (V2) | 3863 | ✅ |
| DS-14 II (V2) | 3864 | ✅ |
| DS-12 II | 3865 | ✅ |
| DC-24 II (V2) | 3866 | ✅ |

</details>

Notes:

- ✅ means the code is listed in `Apps.csv` `HARDWARE`, so the app is offered to that transmitter in the App Store.
- ➖ means the code is a known Jeti transmitter but is not currently offered the app.
- Some models share more than one hardware code across firmware generations, which is why several II/V2 radios appear more than once.
- Hardware codes are sourced from the [jemoview](https://github.com/werinza/jemoview) transmitter type-code table.

### Differences between `ecu.lua` and `ecu_16.lua`

| Capability | `ecu.lua` | `ecu_16.lua` |
| :--- | :--- | :--- |
| Telemetry windows | 2 (full screen and small, both with everything) | 1 (status/fuel/battery) |
| RPM2 / shaft RPM | ✅ | ➖ |
| Alarm audio control switch | separate per-channel switch | single on/off switch for all alarms |
| Alarm message control switch | separate per-channel switch | ➖ |
| Alarm haptic control switch | separate per-channel switch | ➖ |
| Fuel time left, flight summary, pump voltage trend, throttle | ✅ | ➖ |
| Alarm config format | nested objects with `audio`, `message`, `haptic` | plain numeric `high` / `low` thresholds |
| Fuel alarms | multi-threshold array with full alarm objects | percentage `warning` and `critical` thresholds |
| Config validation | strict, with logged errors per field | structure checks, errors via `print()` |
| Config load protection | `pcall`-guarded | `pcall`-guarded |
| Runtime loop protection | `pcall`-guarded, repeated warning on a fault | `pcall`-guarded, repeated warning on a fault |
| Centralized logging | `loghelper.lua` (info/warn/error) | `print()` only |
| Helper libraries | external `require` modules | all helpers inlined |
| Config directories | `turbine/`, `fuel/` | `turbine_16/`, `fuel_16/` |
| Battery types and sounds | `batt/`, `sound/` | the same |

## 📟 Telemetry windows

### Full app: `ecu.lua`

<p align="center">
  <img src="../ecu/docs/normal.jpg" alt="The full screen window in normal flight" width="400">
  <img src="../ecu/docs/small.jpg" alt="The small window" width="400">
</p>

There are two windows, "ECU Dashboard: full screen" and "ECU Dashboard: small". They show the same things:

- **Status line:** what the turbine is doing, and the run time. It is green while the turbine runs, and red with the name of the alarm when something is wrong. Grey `NO DATA` means that the ECU has not been online yet, or was switched off after a planned stop. Red `OFFLINE` means that contact was lost.
- **RPM and EGT** as gauges, with the highest value below. Blue is low, green normal, yellow warning and red alarm. The marks on the gauges show the limits.
- **RPM2** and **pump voltage**, if the ECU sends them.
- **Fuel** as a bar with the percentage left, and the minutes left once the consumption is known.
- **ECU battery** as an identical bar. The charge is calculated from the voltage and the battery type you selected, so it is a rough estimate.

The limits for the colors are in the [config file of each turbine](#ecuturbineturbinejsn). `high` and `low` give alarms. `warning` only changes the color.

### Low-memory app: `ecu_16.lua`

One window with a fuel gauge, turbine status, pump voltage and ECU voltage. RPM and EGT are not shown, but their alarms work.

Status changes always show a message, but only fault statuses (names such as failure, bad, flameout, high temp) also play a sound. The alarm off switch silences all of it.

## 🔌 Supported configuration families

The repository currently contains configuration folders for these converter families:

- `vspeak`
- `digitech`
- `jetcat`
- `kingtech`
- `xicoy`
- `cbelectroniks`
- `ecusimulator`

The turbine profile folders (`ecu/turbine/` and `ecu/turbine_16/`) currently include:

- `amt`
- `behotec`
- `colibri`
- `evojet`
- `graupner`
- `hammer`
- `hornet`
- `jakadofsky`
- `jetcat`
- `kingtech`
- `kingtechg1`
- `kingtechg2`
- `kingtechg3`
- `kingtechg4`
- `kingtechg5`
- `lambert`
- `orbit`
- `pbs`
- `xicoyv6`
- `xicoyv10`
- `xicoyvx`

## 🧮 Supported combinations grid

This grid reflects the current converter-to-turbine combinations present in the repository configuration folders.

| Converter \ Turbine | `amt` | `evojet` | `graupner` | `hammer` | `hornet` | `jakadofsky` | `jetcat` | `kingtech` | `kingtechg1` | `kingtechg2` | `kingtechg3` | `kingtechg4` | `kingtechg5` | `lambert` | `pbs` | `xicoyv6` | `xicoyv10` | `xicoyvx` |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| `cbelectroniks` | ➖ | ➖ | ➖ | ➖ | ➖ | ➖ | ✅ | ➖ | ➖ | ➖ | ➖ | ➖ | ➖ | ➖ | ➖ | ✅ | ✅ | ➖ |
| `digitech` | ➖ | ✅ | ✅ | ✅ | ✅ | ➖ | ✅ | ➖ | ✅ | ✅ | ➖ | ➖ | ➖ | ✅ | ➖ | ✅ | ✅ | ➖ |
| `ecusimulator` | ✅ | ✅ | ➖ | ➖ | ✅ | ✅ | ✅ | ➖ | ➖ | ➖ | ➖ | ➖ | ➖ | ➖ | ✅ | ➖ | ➖ | ➖ |
| `jetcat` | ➖ | ➖ | ➖ | ➖ | ➖ | ➖ | ✅ | ➖ | ➖ | ➖ | ➖ | ➖ | ➖ | ➖ | ➖ | ➖ | ➖ | ➖ |
| `kingtech` | ➖ | ➖ | ➖ | ➖ | ➖ | ➖ | ➖ | ➖ | ✅ | ✅ | ✅ | ✅ | ✅ | ➖ | ➖ | ➖ | ➖ | ➖ |
| `vspeak` | ✅ | ✅ | ➖ | ➖ | ✅ | ✅ | ✅ | ✅ | ➖ | ➖ | ➖ | ➖ | ➖ | ➖ | ✅ | ➖ | ➖ | ➖ |
| `xicoy` | ➖ | ➖ | ➖ | ➖ | ➖ | ➖ | ➖ | ➖ | ➖ | ➖ | ➖ | ➖ | ➖ | ➖ | ➖ | ✅ | ✅ | ✅ |

Notes:

- ✅ means a matching converter/turbine folder combination exists in the repo
- ➖ means there is no matching converter mapping folder currently in the repo
- turbine profile folders `behotec`, `colibri`, and `orbit` exist (with matching status files), but they do not currently appear in any converter-family mapping folder
- some names intentionally differ between converter and turbine families, for example `vspeak -> kingtech` and `kingtech -> kingtechg1`…`kingtechg5`
- the `ecusimulator` converter is a software test source that lets you exercise the app and its alarms without connected ECU hardware
- this grid describes configuration presence in the repo, not a guarantee that every combination has been equally flight-tested

<p align="center"><img src="../assets/divider.svg" alt="" width="100%" height="6"></p>

## 📥 Installation on a transmitter

### Option 1: Install with Jeti Studio from this repository (recommended)

1. Follow [Install with Jeti Studio](../README.md#-install-with-jeti-studio) to add this repository to Jeti Studio. This is only needed once.
2. Connect the transmitter to your computer.
3. Choose **ECU Turbine Telemetry** in the app list and install it. All files the app needs are copied.

The app is also in Jeti's own app list. On older low-memory transmitters, use option 2 with `ecu_16.lc`.

### Option 2: Manual file copy

Copy these items to the transmitter application storage:

- `ecu.lc` or `ecu_16.lc`
- the full `ecu/`, `batt/` and `sound/` folders

After that:

1. start the transmitter normally
2. open the Applications menu
3. add the ECU app
4. select converter type, turbine type, turbine config, battery config, and ECU sensor

## 📝 First-time setup on the transmitter

Typical setup steps:

1. choose the converter family
2. choose turbine family
3. choose turbine config preset
4. choose the ECU telemetry sensor
5. set tank size
6. choose battery config
7. assign alarm control switches

Most combinations are designed so you do not need to edit JSON manually.

### Alarm control switches

`ecu.lua` exposes three independent switches in the setup form:

- **Audio off switch** — disables all warning sounds when active
- **Haptic off switch** — disables all vibration alerts when active
- **Message off switch** — disables all popup messages when active

`ecu_16.lua` exposes a single switch:

- **Alarm off switch** — disables all alarms (audio and message) when active

Assigning a switch is optional. If no switch is assigned, alarms are always enabled.

### Turbine off switch and throttle

`ecu.lua` has two more optional settings. The app works without them:

- **Turbine off switch (on = run)**: the switch you stop the turbine with. The app then knows that a stop was planned. If the turbine is still running 15 seconds after the switch was turned off, the app says "Check switch setup", because the switch is probably reversed. A lightning symbol in the full window shows the position of the switch: green is on, grey is off. It does not show whether the turbine is running.
- **Throttle**: warns if the RPM stays too low for 8 seconds at 70% throttle or more. Full throttle must read as high. A thin line along the left edge of the full window follows the stick, with full throttle at the top. It turns red when the turbine does not follow the throttle, and grey when the turbine switch is off.

With both selected, the app says "Turbine off" and shows the throttle position if you switch a running turbine off with the throttle at 20% or more. That is probably a mistake. A normal stop from idle stays silent.

**Reset pump voltage history** starts the pump voltage comparison again. Use it when you change turbine, pump or fuel filter.

## 📜 Logging and debugging

### Alarm and status logging to the Jeti flight log timeline

Every alarm and status message the app raises is shown as a Jeti message box, which Jeti also records to the **flight log timeline** of the model the app runs on. Because the app follows the silent-cockpit principle, the timeline stays clean during normal operation and only fills with entries when something actually happened.

This makes **post-flight analysis** straightforward: you can scroll the model's log timeline after a flight and see exactly which turbine statuses and alarms occurred, and when, alongside the rest of your recorded telemetry.

### Centralized debug logging

The codebase also includes centralized logging through `ecu/lib/loghelper.lua`.

That means important faults such as these are logged consistently:

- missing config files
- invalid JSON
- missing audio files
- missing sensor mappings
- unknown status codes
- missing status configuration
- offline transition issues

If the app reports `Err` on the transmitter:

1. open the app entry
2. press the transmitter command/debug button
3. capture the debug console output
4. include that output when reporting issues

## 🆘 Errors, crashes, and troubleshooting on the transmitter

### Common error situations

The app now logs important failure paths such as:

- missing config files
- invalid JSON config content
- missing audio files
- missing sensor mappings
- unknown turbine status codes
- missing status configuration
- ECU/sensor offline conditions
- incomplete or invalid runtime configuration

### Where the logs are

Runtime logs are written with `print(...)` through the shared logger and appear in the transmitter's **application debug / command console**.

They are also available through Jeti logging, so the log messages can be reviewed later when you analyze recorded telemetry data.

If the app shows `Err` or appears to fail during startup:

1. open the transmitter **Applications** menu
2. highlight the ECU app
3. press the **CMD / command** button
4. read or photograph the displayed debug log

Typical log lines look like this:

- `[ECU][ERROR][validateConfig] Missing converter sensor map`
- `[ECU][ERROR][loadhelper.fileJson] File not found: ...`
- `[ECU-16][WARN][processStatus] Unknown status code: ...`

### How to solve transmitter startup failures or crashes

<details>
<summary><b>Open the 10-step startup checklist</b></summary>

Use this checklist in order:

1. **Confirm the correct compiled file is installed**
   - newer transmitters: `ecu.lc`
   - older/lower-memory transmitters: `ecu_16.lc`

2. **Confirm the full `ecu/` asset folder was copied**
   - the `batt/` and `sound/` folders are needed too
   - missing JSON, locale, or audio files can break startup or leave the app unusable

3. **Open the debug console log**
   - the first `ERROR` line usually points to the failing file, sensor map, or status config

4. **Re-copy the app files if the update may have been partial**
   - replace the compiled file and the `ecu/`, `batt/` and `sound/` folders together

5. **Check the selected configuration on the transmitter**
   - verify converter family, turbine family, turbine config, battery config, and ECU sensor were selected correctly

6. **If the app says `NO CONFIG` or `UNCONFIG`**
   - reopen setup and select the missing configuration items again
   - verify that the chosen converter/turbine combination actually exists in the repo-supported config set

   - **`CONFIG ERR` / `NOT MONITORED`** means the selected configuration is unusable and **nothing is being monitored**. The app repeats an error sound and a message every 30 seconds until it is fixed. Check the debug console for the failing file, then reselect the configuration
   - selecting the empty `...` entry in the sensor menu switches monitoring off (`NO CONFIG`)

7. **If the app says `OFFLINE`**
   - the app started, but the critical telemetry (status, RPM, EGT) is not currently valid
   - verify the ECU is powered, the converter is connected, and the correct telemetry sensor was selected

8. **If the log mentions missing or invalid JSON**
   - re-copy the affected configuration files
   - if you customized JSON manually, validate the syntax and restore a known-good file if needed

9. **If the log mentions missing audio files**
   - re-copy the `sound/` folder. If a sound is missing, the app beeps instead

10. **If the app still crashes after a clean copy**
    - remove the app entry from the transmitter
    - copy the files again
    - add the app again
    - collect a fresh debug log before changing other settings

</details>

### Best way to report a crash

When reporting a transmitter crash or startup failure, include:

- transmitter model
- whether you used `ecu.lc` or `ecu_16.lc`
- selected converter family
- selected turbine family/config
- a photo or screenshot of the **CMD/debug console log**
- whether the app showed `Err`, `NO CONFIG`, `UNCONFIG`, or `OFFLINE`

## 🎬 Legacy videos

| | Video |
| :---: | :--- |
| ▶️ | [Installation and setup](https://youtu.be/tsEkAW4Y2tU) |
| ▶️ | [Normal usage simulation](https://youtu.be/evyAzlbLs68) |
| ▶️ | [Alarm-heavy flight simulation](https://youtu.be/_tN6GDu43rU) |
| ▶️ | [ECU simulator test rig](https://youtu.be/EmGTHrpVQJE) |

## 📸 Screenshots

<table>
  <tr>
    <td align="center" width="50%"><img src="../ecu/docs/alarm%20-%20egt%20high.jpg" alt="EGT too high" width="100%"><br><sub>Alarm: EGT too high</sub></td>
    <td align="center" width="50%"><img src="../ecu/docs/alarm%20-%20fuel%20critical.jpg" alt="Fuel critical" width="100%"><br><sub>Alarm: fuel critical</sub></td>
  </tr>
  <tr>
    <td align="center" width="50%"><img src="../ecu/docs/summary.jpg" alt="Flight summary after landing" width="100%"><br><sub>Flight summary after a planned stop</sub></td>
    <td align="center" width="50%"><img src="../ecu/docs/configuration.jpg" alt="Setup menu" width="100%"><br><sub>Setup menu</sub></td>
  </tr>
</table>

<p align="center"><img src="../assets/divider.svg" alt="" width="100%" height="6"></p>

## 🧠 Technical reference

### Runtime architecture

```mermaid
%%{init: {'theme':'base','themeVariables':{'primaryColor':'#ffb072','primaryTextColor':'#1b1b1f','primaryBorderColor':'#c2410c','secondaryColor':'#bae6fd','tertiaryColor':'#e2e8f0','lineColor':'#8b95a7','textColor':'#8b95a7','signalColor':'#8b95a7','signalTextColor':'#8b95a7','actorBkg':'#ffb072','actorBorder':'#c2410c','actorTextColor':'#1b1b1f','noteBkgColor':'#bae6fd','noteTextColor':'#1b1b1f'}}}%%
flowchart LR
    A[Selected ECU sensor] --> B[Converter sensor map]
    B --> C[Normalized runtime state]
    C --> D[Fuel processing]
    C --> E[Generic sensor alarms]
    C --> F[Status decoding]
    D --> G[Alarm helper]
    E --> G
    F --> G
    C --> H[Telemetry windows]
    D --> I[Log helper]
    E --> I
    F --> I
    G --> J[Audio / message / haptic]
```

### Status decoding

Raw numeric ECU status codes are turned into named statuses in two lookups. This is why a new turbine usually needs both a converter `statusmap` and a matching `status/<turbine>.jsn`:

```mermaid
%%{init: {'theme':'base','themeVariables':{'primaryColor':'#ffb072','primaryTextColor':'#1b1b1f','primaryBorderColor':'#c2410c','secondaryColor':'#bae6fd','tertiaryColor':'#e2e8f0','lineColor':'#8b95a7','textColor':'#8b95a7','signalColor':'#8b95a7','signalTextColor':'#8b95a7','actorBkg':'#ffb072','actorBorder':'#c2410c','actorTextColor':'#1b1b1f','noteBkgColor':'#bae6fd','noteTextColor':'#1b1b1f'}}}%%
flowchart TD
    A[Raw status sensor value] --> B{Sensor valid?}
    B -->|No| C[Show OFFLINE]
    B -->|Yes| D["statusmap lookup in converter config.jsn"]
    D -->|Code missing| E["Log: Unknown status code"]
    D -->|Name found| F{Same as previous status?}
    F -->|Yes| G[Do nothing]
    F -->|No| H{Startup grace period over?}
    H -->|No| G
    H -->|Yes| I["status/turbine.jsn lookup by name"]
    I -->|Name missing| J["Log: Unknown status config"]
    I -->|Found| K["Alarm helper: audio, message, haptic"]
```

### Configuration assembly

```mermaid
%%{init: {'theme':'base','themeVariables':{'primaryColor':'#ffb072','primaryTextColor':'#1b1b1f','primaryBorderColor':'#c2410c','secondaryColor':'#bae6fd','tertiaryColor':'#e2e8f0','lineColor':'#8b95a7','textColor':'#8b95a7','signalColor':'#8b95a7','signalTextColor':'#8b95a7','actorBkg':'#ffb072','actorBorder':'#c2410c','actorTextColor':'#1b1b1f','noteBkgColor':'#bae6fd','noteTextColor':'#1b1b1f'}}}%%
flowchart LR
    T["turbine/turbine/preset.jsn"] --> C[Runtime config]
    B["batt/type.jsn"] --> C
    A["ecuv/config.jsn"] --> C
    F["fuel/config.jsn"] --> C
    S["status/turbine.jsn"] --> C
    V["converter/converter/turbine/config.jsn"] --> C
    C --> R[ecu.lua runtime loop]
```

`ecu_16.lua` uses the `turbine_16/` and `fuel_16/` folders plus the same battery types and converter config, and takes its status alert behavior from the turbine `_16` preset instead of `status/<turbine>.jsn`. Its status decoding also shows `Status <n>` for an unmapped code instead of logging an error.

### Startup flow

```mermaid
%%{init: {'theme':'base','themeVariables':{'primaryColor':'#ffb072','primaryTextColor':'#1b1b1f','primaryBorderColor':'#c2410c','secondaryColor':'#bae6fd','tertiaryColor':'#e2e8f0','lineColor':'#8b95a7','textColor':'#8b95a7','signalColor':'#8b95a7','signalTextColor':'#8b95a7','actorBkg':'#ffb072','actorBorder':'#c2410c','actorTextColor':'#1b1b1f','noteBkgColor':'#bae6fd','noteTextColor':'#1b1b1f'}}}%%
flowchart TD
    A[App init] --> B[Load persisted selections]
    B --> C[Refresh available converter and turbine choices]
    C --> D[Load JSON configuration files]
    D --> E{Configuration valid?}
    E -->|Yes| F[Register telemetry windows]
    F --> G[Enter runtime loop]
    E -->|No| H[Log error and show message]
```

### Configuration model

The app is built around configuration files instead of per-user code edits.

At startup, the selected combination is assembled from:

- converter config in `ecu/converter/.../config.jsn`
- turbine config in `ecu/turbine/.../*.jsn` or `ecu/turbine_16/.../*.jsn`
- battery type in `batt/*.jsn`, and the ECU battery alarms in `ecu/ecuv/config.jsn`
- fuel config in `ecu/fuel/config.jsn` or `ecu/fuel_16/config.jsn`
- status config in `ecu/status/*.jsn`
- locale config in `ecu/locale/*.jsn`

`ecu.lua` uses the full `turbine/` and `fuel/` schemas. `ecu_16.lua` uses the reduced `turbine_16/` and `fuel_16/` schemas to save memory.

The menus on the transmitter are filesystem-driven:

- converter menu = folders in `ecu/converter/`
- turbine menu = folders inside `ecu/converter/<converter>/`
- turbine config menu = `.jsn` files in `ecu/turbine/<turbine>/` or `ecu/turbine_16/<turbine>/`
- battery menu = `.jsn` files in `batt/`

This means a new turbine will not appear in setup unless the expected folders and files exist in the right places.

All `.jsn` files are parsed as strict JSON. Keep them strict:

- no trailing commas
- no comments inside JSON
- quoted keys and string values
- matching braces and brackets

> [!CAUTION]
> One malformed `.jsn` file is enough to break startup or leave the app in an unusable configuration.

### From `senslist.lua` output to a converter config

This section is for contributors who want to turn a `senslist.lua` capture into repository config files. If you only want to **request** support, follow [Is your turbine missing?](senslist.md) instead.

#### What `senslist.lua` does

- reads all telemetry sensors from `system.getSensors()` once at app start (GPS-type sensors, types 5 and 9, are skipped because their values are not numeric)
- polls live values via `system.getSensorByID()` every loop cycle
- displays all sensor groups and their parameters in the **Applications menu** (Menu → Applications → SensorList), 8 rows at a time
- shows `param`, `label`, live value, unit, and a `?` indicator for sensors not yet reporting valid data
- redraws the form on any key press, so **F1** refreshes the live values and **Up/Down** scrolls
- on **F5**: writes one valid JSON discovery file per top-level sensor group to `Apps/<sensor-label>.jsn`, overwriting any existing file
- prints a summary to the debug console

#### What it does not do

- it does not generate a finished runtime config for `ecu/`
- it does not discover the meaning of each numeric ECU status code
- it does not replace testing on live telemetry or in the emulator

#### Output file format

Each `Apps/<sensor-label>.jsn` contains the full descriptor and last-polled live values for every sub-sensor in that group:

```json
{
    "id"      : 12345,
    "label"   : "Vspeak",
    "sensors" : {
        "EGT" : {
            "param"    : 2,
            "unit"     : "°C",
            "type"     : 1,
            "decimals" : 0,
            "value"    : 634.0,
            "max"      : 856.0,
            "valid"    : true
        }
    }
}
```

> [!IMPORTANT]
> This file is a discovery record only. It is not a finished `ecu/converter/` config file and must not be copied directly into `ecu/`.

#### Recommended workflow

```mermaid
%%{init: {'theme':'base','themeVariables':{'primaryColor':'#ffb072','primaryTextColor':'#1b1b1f','primaryBorderColor':'#c2410c','secondaryColor':'#bae6fd','tertiaryColor':'#e2e8f0','lineColor':'#8b95a7','textColor':'#8b95a7','signalColor':'#8b95a7','signalTextColor':'#8b95a7','actorBkg':'#ffb072','actorBorder':'#c2410c','actorTextColor':'#1b1b1f','noteBkgColor':'#bae6fd','noteTextColor':'#1b1b1f'}}}%%
flowchart TD
    A["senslist.lua capture<br/>Apps/label.jsn + status code table"] --> B[Map params to runtime names]
    B --> C["ecu/converter/converter/turbine/config.jsn<br/>sensormap, fuel.countingdown, statusmap"]
    A --> D[Status names from the ECU manual]
    D --> C
    D --> E["ecu/status/turbine.jsn<br/>audio, message, haptic per status"]
    A --> F[Limits from the turbine data sheet]
    F --> G["ecu/turbine/turbine/preset.jsn<br/>and ecu/turbine_16/turbine/preset.jsn"]
    C --> H[Test in emulator or on transmitter]
    E --> H
    G --> H
    H --> I{Debug log clean?}
    I -->|No| B
    I -->|Yes| J[Commit and release]
```

1. collect the capture as described in [Is your turbine missing?](senslist.md), or receive it from a user
2. note the top-level sensor label and each child parameter
3. translate child labels into ECU app runtime names:
   - `rpm` — turbine RPM
   - `rpm2` — shaft RPM or secondary RPM
   - `egt` — exhaust gas temperature
   - `pumpv` — pump voltage
   - `ecuv` — ECU battery voltage
   - `fuel` — remaining or consumed fuel
   - `status` — raw numeric ECU status code
4. create or update `ecu/converter/<converter>/<turbine>/config.jsn` with the discovered `param` numbers, and set `fuel.countingdown` according to whether the fuel value falls or rises during a run
5. build `statusmap` from the numeric status codes the user reported (a status code that is missing here is logged as `Unknown status code`)
6. create or update the matching turbine, status, battery, and fuel JSON files
7. test in the emulator or on the transmitter and watch the debug log for missing keys, unknown statuses, or missing files
8. ask the reporter to confirm on their real turbine before releasing

A fragment of a `senslist.lua` capture and the config it leads to:

```text
senslist.lua row            config.jsn sensormap
P2  EGT      634 °C     ->  "egt"    : "2"
P8  RPM    41200 rpm    ->  "rpm"    : "8"
P1  Status     4        ->  "status" : "1"   and   "statusmap": { "4": "Ready" }
```

The ECU app stores the selected top-level sensor `id` when the user picks the ECU sensor in setup. Configuration authors normally only need the `param` numbers from `senslist.lua`.

In practice:

- if a turbine uses an existing converter layout with the same status naming, you may only need new presets under `ecu/turbine/` and `ecu/turbine_16/`
- if the telemetry layout or status codes differ, you also need a new `ecu/converter/<converter>/<turbine>/config.jsn`
- if the named statuses differ, you also need a matching `ecu/status/<turbine>.jsn`

### JSON file reference

<details>
<summary><b>Show all JSON file schemas</b></summary>

#### `ecu/converter/<converter>/<turbine>/config.jsn`

Purpose:

- maps converter-specific telemetry params into the common runtime names
- tells the fuel helper whether the raw fuel value counts down or up
- translates raw numeric status codes into named statuses

Expected keys:

- `sensormap`
  - object keyed by runtime sensor name
  - values are Jeti `param` numbers, usually stored as strings
  - use `0` or omit a key if a sensor is not provided by the converter
- `fuel.countingdown`
  - `true` when the ECU reports remaining fuel directly
  - `false` when the ECU reports consumed fuel and the app must calculate fuel remaining
- `statusmap`
  - object keyed by raw numeric status codes as strings
  - values are human-readable status names

Common `sensormap` keys are:

- `rpm`
- `rpm2`
- `egt`
- `pumpv`
- `ecuv`
- `fuel`
- `status`

#### `ecu/turbine/<turbine>/*.jsn`

Purpose:

- defines full-version turbine sensor thresholds and alarm behavior for `ecu.lua`

Typical top-level keys are:

- `rpm`
- `rpm2`
- `egt`
- `pumpv`

Each sensor block uses this shape:

- `sensorname`
- `high`
- `low`
- `warning` - `rpm` and `egt` only: the gauge turns yellow from here. No alarm
- `power` - `rpm` only: the lowest RPM to expect at 70% throttle, for the "Turbine not responding" alarm

> [!NOTE]
> The `warning` and `power` values are estimates and the same for most turbines. Adjust them to your turbine.

Each `high` and `low` block contains alarm metadata such as:

- `text` - human-readable alarm label used when the warning is presented, for example `EGT high` or `RPM low`
- `value` - numeric threshold that triggers the alarm
- `message.enable` - enables or disables the Jeti popup message for that threshold
- `message.seconds` - how long the popup message stays visible
- `audio.enable` - enables or disables playback of the configured warning sound
- `audio.file` - `.wav` file to play from `Apps/sound/`
- `haptic.enable` - enables or disables transmitter vibration for that threshold
- `haptic.stick` - which side should vibrate, typically `left` or `right`
- `haptic.vibrationProfile` - Jeti vibration pattern/profile number used for the haptic alert

The intended operating model is a **silent cockpit**: in normal operation the app should stay quiet from sound and vibration, and only produce audio/haptic alerts when a real warning, failure, or other meaningful abnormal condition occurs. Normal running states can still use text messages when useful, but audio and vibration should remain reserved for real issues.

These files normally cover turbine-specific limits only. Battery, fuel, and status behavior are merged in from separate JSON files.

#### `ecu/turbine_16/<turbine>/*.jsn`

Purpose:

- defines the reduced threshold schema used by `ecu_16.lua`

Schema difference from the full version:

- uses plain numeric `high` and `low` values instead of nested alarm objects
- typically includes `rpm`, `rpm2`, `egt`, `pumpv`, and `status`
- `status` usually only needs `sensorname`

#### `batt/*.jsn`

Purpose:

- defines the voltages of a battery type. Shared by all apps, including the Radial Dashboard

Available types: `lipo-1s` … `lipo-6s`, `life-1s` … `life-6s`, `a123-1s` … `a123-6s`, `liion-2s`, `liion-3s`, `nimh-04s` … `nimh-06s` and `nicd-06s` … `nicd-12s`.

Keys:

- `type` and `cells`
- `low` - empty: 0 % on the bar, red, and the low battery alarm
- `warning` - the bar turns yellow
- `high` - full: 100 % on the bar. A higher voltage gives an alarm

#### `ecu/ecuv/config.jsn`

Purpose:

- defines the text, sound, message and vibration of the ECU battery alarms in the full app

#### `ecu/fuel/config.jsn`

Purpose:

- defines full-version fuel handling and fuel alarms

Keys:

- `sensorname`
- `tanksize`
- `unit`
- `sensorproblem`
- `alarms`

`alarms` is an array of alarm objects. Keep the array ordered from the lowest remaining-fuel threshold to the highest threshold, because the runtime uses the first threshold that matches.

`fuelhelper` combines this file with `converter.fuel.countingdown` to decide whether the raw fuel value represents remaining fuel or consumed fuel.

#### `ecu/fuel_16/config.jsn`

Purpose:

- defines the low-memory fuel display and warning thresholds

Keys:

- `sensorname`
- `tanksize`
- `decimals`
- `unit`
- `label`
- `warning`
- `critical`

#### `ecu/status/<turbine>.jsn`

Purpose:

- defines what the app should do when the ECU enters a named status

Schema:

- top-level `sensorname` is `status`
- every other top-level key is a named ECU status such as `Run`, `Off`, `Failure`, or `Accelerate`
- each status entry defines `text`, `message`, `audio`, and `haptic` behavior

The values in `converter/.../config.jsn -> statusmap` should match these status keys exactly. If they do not match, the app logs the status as unknown or missing configuration.

#### `ecu/locale/<language>.jsn`

Purpose:

- stores translated UI text

Used for:

- app name
- setup menu labels
- telemetry window titles
- switch labels

The app first tries `system.getLocale()` and then falls back to `ecu/locale/en.jsn`.

Supported languages:

| File     | Language          |
| -------- | ----------------- |
| `en.jsn` | English (default) |
| `de.jsn` | German            |
| `es.jsn` | Spanish           |
| `fr.jsn` | French            |
| `it.jsn` | Italian           |
| `no.jsn` | Norwegian         |

Each locale file is a flat JSON object with the same 19 keys:

- `appName` - application name shown in the transmitter menu
- `window1`, `window2` - telemetry window titles
- `selectConverterType`, `selectTurbineType`, `selectTurbineConfig`, `selectBatteryConfig`, `selectTurbineSensor`, `selectLeftTurbineSensor` - setup menu labels
- `alarmOffSwitch`, `AudioOffSwitch`, `HapticOffSwitch`, `MessageOffSwitch`, `turbineOffSwitch`, `throttle` - switch and control labels
- `resetPump` - link that resets the pump voltage history
- `fuel`, `battery`, `pump` - words in the telemetry windows

Technical tokens (`ECU`, `RPM`, `EGT`, `volt`) and the product name `ECU Dashboard` are kept consistent across all languages.

To add a new language:

1. Copy `ecu/locale/en.jsn` to `ecu/locale/<code>.jsn`, where `<code>` is the two-letter code returned by `system.getLocale()` on your transmitter.
2. Translate the values only; do not rename, add, or remove keys.
3. Keep every file at the same 19 keys so the interface stays complete in all languages.

</details>

### Minimal file set when adding support

For a new full-version converter/turbine combination, the usual minimum is:

- `ecu/converter/<converter>/<turbine>/config.jsn`
- `ecu/turbine/<turbine>/<preset>.jsn`
- `ecu/status/<turbine>.jsn`

For the low-memory version, add:

- `ecu/turbine_16/<turbine>/<preset>.jsn`

Usually you can reuse the shared battery and fuel presets unless the converter requires a genuinely different battery or fuel interpretation.

If you want the same turbine family to be selectable in both active entrypoints, keep `ecu/turbine/<turbine>/` and `ecu/turbine_16/<turbine>/` aligned.

### Repository layout

```text
.
├── ecu.lua                # Main full-featured entrypoint
├── ecu_16.lua             # Lower-memory entrypoint
├── ecu.lc                 # Compiled app for newer transmitters
├── ecu_16.lc              # Compiled app for older transmitters
├── senslist.lua           # Sensor discovery utility (temporary app)
├── docs/                  # Jeti Lua API documentation
├── batt/                  # Battery types, shared by all apps
├── sound/                 # Voice files, shared by all apps
├── tests/                 # Simulated flights, run on a computer
├── ecu/
│   ├── converter/         # Converter-specific sensor/status mapping
│   ├── ecuv/              # Alarms for the ECU battery
│   ├── fuel/              # Fuel config for full app
│   ├── fuel_16/           # Fuel config for low-memory app
│   ├── lib/               # Shared helpers used by entrypoints
│   ├── locale/            # Language files (de, en, es, fr, it, no)
│   ├── status/            # Turbine status definitions
│   ├── turbine/           # Turbine profiles for full app
│   └── turbine_16/        # Turbine profiles for low-memory app
└── pack_for_jeti_appstore.sh  # Packaging helper for app-store archive
```

### Shared helper modules

Important helpers under `ecu/lib/`:

- `alarmhelper.lua` - audio, message, and haptic alarm dispatch
- `drawhelper.lua` - shared telemetry drawing helpers
- `flighthelper.lua` - run time, fuel time left, flight summary, pump voltage trend and throttle check
- `fuelhelper.lua` - fuel calculations and threshold helpers
- `loadhelper.lua` - JSON/file loading helpers
- `loghelper.lua` - centralized `info`, `warn`, and `error` logging
- `sensorhelper.lua` - sensor discovery/menu helpers
- `tablehelper.lua` - directory/file-backed selection list helpers
- `window1.lua` - draws both telemetry windows
- `ecuvhelper.lua` - placeholder module reserved for future ECU-voltage helpers
- `fakesensor.lua` - development-only fake sensor source for testing without live telemetry (its `require` is commented out in the entrypoints)

### Local development

<details>
<summary><b>Toolchain and validation commands</b></summary>

#### Lua version

This project targets **Lua 5.3** behavior, matching the Jeti Lua environment documented in `docs/JETIDCDS_Lua_API_1.5.pdf`.

#### Recommended macOS tooling

Install local tools with Homebrew:

```bash
brew install lua stylua luacheck
lua -v
luac -v
stylua --version
luacheck --version
```

#### Useful validation commands

Run syntax checks on the active entrypoints and key helpers:

```bash
luac -p ecu.lua
luac -p ecu_16.lua
luac -p ecu/lib/loadhelper.lua
luac -p ecu/lib/alarmhelper.lua
luac -p ecu/lib/loghelper.lua
```

Run the simulated flights, which cover both versions and every converter:

```bash
lua tests/ecu_test.lua
```

Run linting if `luacheck` is installed:

```bash
luacheck ecu.lua ecu_16.lua ecu/lib
```

Format code when you want a formatting pass:

```bash
stylua ecu.lua ecu_16.lua ecu/lib
```

</details>

### Packaging and publishing

See [For developers](../README.md#-for-developers) in the README.

### External documentation

- Jeti Lua API PDF: `docs/JETIDCDS_Lua_API_1.5.pdf`
- Jeti website: http://jetimodel.com/

### Contributing

Useful contributions include:

- testing on additional ECU converters and turbines
- validating alarm thresholds and best-practice presets
- improving translations in `ecu/locale/`
- reporting reproducible debug logs from transmitter or emulator runs

When changing code, keep these priorities in mind:

- memory usage matters
- stability matters more than clever abstractions
- `ecu.lua` and `ecu_16.lua` must remain intentionally separate entrypoints
