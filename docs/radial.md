[← All apps](../README.md)

# Radial Dashboard

Monitors the temperature of every cylinder, the RPM and the ignition battery on radial engines with **1 to 9 cylinders**. It stays silent until something is wrong, and then tells you by voice, message and vibration. You pick your engine from a list, and the number of cylinders and all limits follow.

<p align="center">
  <img src="../assets/radial-demo.gif" alt="A flight from engine start to planned stop, with an RPM warning, an overheating cylinder and a low ignition battery" width="480"><br>
  <em>A simulated flight in the Jeti DC-24 emulator, from engine start to planned stop</em>
</p>

[What you see](#what-you-see) • [Alarms](#what-it-warns-about) • [Installation](#-installation) • [Setup](#setup) • [Engines](#engines-and-limits) • [How it works](#how-it-works)

## What you see

<p align="center">
  <img src="../radial/docs/cylinders-3.jpg" alt="Three cylinders" width="260">
  <img src="../radial/docs/normal.jpg" alt="Five cylinders" width="260">
  <img src="../radial/docs/cylinders-9.jpg" alt="Nine cylinders" width="260">
</p>

- **The engine at a glance**, seen from the front with cylinder 1 at 12 o'clock and the others counted counter clockwise.
- **Each cylinder** shows its temperature now, with the highest value beside it.
- **Colors:** 🟦 cold, 🟩 normal, 🟨 warning, 🟥 critical with a flashing outline. Light grey means that no sensor is selected. Darker grey with a `?` means that the sensor is lost.
- **RPM** now, highest and lowest, and the engine state. The RPM turns yellow and red at its limits.
- **Ignition battery:** a bar with the charge left and the voltage, and above it the current and used mAh. It is green, yellow or red, like the battery bar in the turbine dashboard, and only shown if you select a battery.
- **Two windows:** "Radial Dashboard" (full screen) and "Radial small".

<p align="center">
  <img src="../radial/docs/message.jpg" alt="Cylinder 4 critical" width="260">
  <img src="../radial/docs/battery.jpg" alt="Ignition battery low" width="260">
  <img src="../radial/docs/small.jpg" alt="The small window" width="260">
</p>

## What it warns about

| Alarm | When | Vibration |
| :--- | :--- | :---: |
| Cylinder temperature | Above the warning or critical limit for 2 seconds | Critical |
| High RPM | Above the warning or critical limit for 2 seconds | Critical |
| Low RPM | Below the low limit for 2 seconds while the engine runs | ✅ |
| Engine not responding | Throttle at 70% or more for 5 seconds, but the RPM stays too low. Only with a throttle control selected | ✅ |
| Ignition switched off | The ignition is switched off while the engine runs with the throttle at 20% or more. Only with a throttle control selected | ✅ |
| Throttle high | The ignition is switched on with the throttle at 20% or more while the engine is not running. Only with a throttle control selected | ✅ |
| Ignition still on | The ignition has been on for 3 minutes after the engine stopped. Repeated every 3 minutes, up to 3 times | – |
| Engine stopped | The engine stops without the ignition switch being turned off | ✅ |
| Ignition battery low | For 5 seconds below the warning voltage of the battery type, or 80% of the capacity used | ✅ |
| Ignition battery critical | For 5 seconds below the lowest voltage of the battery type, or 90% of the capacity used | ✅ |
| Ignition current high | Above the limit of the engine file for 5 seconds | – |
| Check ignition battery type | The voltage is too high for the selected battery type | – |
| Sensor lost | A sensor gives no valid data for 5 seconds | RPM sensor |
| Telemetry lost | All sensors are lost. Repeated up to 5 times | ✅ |

Critical temperature, RPM and battery alarms repeat every 30 seconds for as long as they last, and so do low RPM and "Engine not responding". The others are given once, except "Ignition still on". Every alarm is also a transmitter message, which Jeti writes to the flight log.

After a planned stop, temperature alarms wait 10 minutes, because the cylinders get warmer for a while when the engine stops.

## 📥 Installation

### Option 1: Install with Jeti Studio from this repository (recommended)

1. Follow [Install with Jeti Studio](../README.md#-install-with-jeti-studio) to add this repository to Jeti Studio. This is only needed once.
2. Connect the transmitter to your computer.
3. Choose **Radial Dashboard** in the app list and install it. All files the app needs are copied.

### Option 2: Manual file copy

Copy `radial.lc` and the full `radial/`, `batt/` and `sound/` folders to `Apps/` on the transmitter. The last two are shared with the turbine dashboard.

## Setup

<p align="center">
  <img src="../radial/docs/setup.jpg" alt="Engine and sensor selection" width="400">
  <img src="../radial/docs/engines.jpg" alt="The list of Moki engines" width="400">
</p>

1. Turn the model on so that the sensors are detected, and add the app under Applications → User Applications.
2. Open **Radial Dashboard** and choose **Engine make** and **Engine**. The cylinders and limits are shown below. Use the make `other` if yours is not listed.
3. Select the RPM sensor. If there is only one, it is already selected.
4. Select a temperature sensor for each cylinder. Leave cylinders without a sensor at `---`.
5. Select the **ignition switch**, where on means that the engine can run. Without it, every engine stop gives an alarm. A lightning symbol in the full window shows the position of the switch: green is on, grey is off. It does not show whether the ignition has power.
6. Optional: select your **throttle stick**. See [Throttle](#throttle).
7. Optional: select a switch that turns off alarm sound and vibration. Messages are still shown.
8. Optional: select the **ignition battery**. See [Ignition battery](#ignition-battery).
9. Add the **Radial Dashboard** or **Radial small** window to the displayed telemetry.

> [!IMPORTANT]
> Updating from version 1.0: the limits you set in the menu are not used any more. Choose your engine and select the sensors again.

### Throttle

The app works without it. With the throttle selected, it knows what you ask the engine for:

- **Engine not responding** warns when the throttle is high but the engine does not follow.
- The messages for a stopped or too slow engine include the throttle position, for example "Engine stopped, throttle 45%". This is written to the flight log and helps you find the cause afterwards.
- **Ignition switched off** and **Throttle high** warn if you use the ignition switch with the throttle up, which is probably a mistake.
- **A thin line along the left edge** of the full window follows the stick, with full throttle at the top. It turns red when the engine does not follow, and grey when the ignition is off.

Full throttle must read as high. If your stick works the other way, reverse it when you select it.

### Ignition battery

Choose the battery type, for example `lipo-2s`. The menu then shows the sensors, and you can select any of them:

- **Voltage** is compared with the limits of the battery type. Without a capacity, the charge in percent is a rough estimate from the voltage.
- **Used mAh** together with the **capacity** gives a more accurate charge.
- **Current** warns if the ignition uses more than normal.

The battery types are files in [`batt/`](../batt), shared with the turbine dashboard.

## Engines and limits

> [!WARNING]
> Most of these limits are **estimates**. No temperature limits from the manufacturers were found, and for several engines no RPM limits either. Compare them with the manual of your engine, and watch the temperatures on the first flights: they also depend on where the sensors are mounted.

<details>
<summary><b>Show all engines and their limits</b></summary>

| Engine | Cylinders | Normal from / warning / critical (°C) | RPM low / warning / critical | Lowest RPM at 70% throttle | Estimated |
| :--- | :---: | :---: | :---: | :---: | :--- |
| Moki S 150 | 5 | 90 / 130 / 140 | 800 / 5,600 / 6,200 | 2,800 | All |
| Moki S 180 | 5 | 90 / 130 / 140 | 800 / 5,700 / 6,200 | 2,800 | High RPM, temperatures |
| Moki S 215 | 5 | 90 / 130 / 140 | 800 / 4,800 / 5,500 | 2,500 | All |
| Moki S 250/7 | 7 | 90 / 130 / 140 | 800 / 4,800 / 5,500 | 2,500 | All |
| Moki S 250 | 5 | 90 / 130 / 140 | 800 / 4,800 / 5,500 | 2,500 | RPM: handbook. Temperature: see below |
| Moki S 300 | 5 | 90 / 130 / 140 | 800 / 4,800 / 5,500 | 2,500 | Temperatures |
| Moki S 350/7 | 7 | 90 / 130 / 140 | 800 / 4,800 / 5,500 | 2,500 | All |
| Moki S 400 | 5 | 90 / 130 / 140 | 800 / 4,400 / 5,000 | 2,200 | High RPM, temperatures |
| UMS 3-100 | 3 | 70 / 130 / 145 | 800 / 6,000 / 6,300 | 2,800 | All |
| UMS 5-100 | 5 | 70 / 130 / 145 | 800 / 6,000 / 6,300 | 2,800 | All |
| UMS 5-125 | 5 | 70 / 130 / 145 | 800 / 6,000 / 6,300 | 2,800 | All |
| UMS 5-150 | 5 | 70 / 130 / 145 | 800 / 5,800 / 6,000 | 2,700 | All |
| UMS 5-180 | 5 | 70 / 130 / 145 | 800 / 5,800 / 6,000 | 2,700 | All |
| UMS 5-210 | 5 | 70 / 130 / 145 | 800 / 5,800 / 6,000 | 2,700 | All |
| UMS 5-260 | 5 | 70 / 130 / 145 | 800 / 5,300 / 5,500 | 2,500 | All |
| UMS 5-55 | 5 | 70 / 130 / 145 | 800 / 6,000 / 6,300 | 2,800 | All |
| UMS 5-75 | 5 | 70 / 130 / 145 | 800 / 6,000 / 6,300 | 2,800 | All |
| UMS 7-160 | 7 | 70 / 130 / 145 | 800 / 5,800 / 6,000 | 2,700 | Temperatures |
| UMS 7-260 | 7 | 70 / 130 / 145 | 800 / 5,300 / 5,500 | 2,500 | Temperatures |
| UMS 7-35 | 7 | 70 / 130 / 145 | 800 / 6,100 / 6,300 | 2,800 | Temperatures |
| UMS 7-50 | 7 | 70 / 130 / 145 | 800 / 6,100 / 6,300 | 2,800 | Temperatures |
| UMS 7-77 | 7 | 70 / 130 / 145 | 800 / 6,000 / 6,300 | 2,800 | Temperatures |
| UMS 7-90 | 7 | 70 / 130 / 145 | 800 / 6,000 / 6,300 | 2,800 | Temperatures |
| UMS 9-115 | 9 | 70 / 130 / 145 | 800 / 6,000 / 6,300 | 2,800 | Temperatures |
| UMS 9-99 | 9 | 70 / 130 / 145 | 800 / 6,000 / 6,300 | 2,800 | Temperatures |
| Saito FA-120R3 | 3 | 80 / 150 / 170 | 1,400 / 9,700 / 10,000 | 4,500 | Temperatures |
| Saito FA-170R3 | 3 | 80 / 150 / 170 | 1,500 / 9,200 / 9,500 | 4,300 | Temperatures |
| Saito FA-200R3 | 3 | 80 / 150 / 170 | 1,400 / 9,200 / 9,500 | 4,300 | Temperatures |
| Saito FA-325R5 | 5 | 80 / 150 / 170 | 1,300 / 7,200 / 7,500 | 3,400 | Temperatures |
| Saito FA-450R3 | 3 | 80 / 150 / 170 | 900 / 6,500 / 6,800 | 3,100 | Temperatures |
| Saito FA-90R3 | 3 | 80 / 150 / 170 | 1,500 / 9,700 / 10,000 | 4,500 | Temperatures |
| Saito FG-19R3 | 3 | 80 / 150 / 170 | 1,400 / 9,700 / 10,000 | 4,500 | Temperatures |
| Saito FG-33R3 | 3 | 80 / 150 / 170 | 1,300 / 9,200 / 9,500 | 4,300 | Temperatures |
| Saito FG-60R3 | 3 | 80 / 150 / 170 | 1,100 / 6,700 / 7,000 | 3,200 | Temperatures |
| Saito FG-73R5 | 5 | 80 / 150 / 170 | 900 / 7,500 / 7,800 | 3,500 | Temperatures |
| Saito FG-84R3 | 3 | 80 / 150 / 170 | 1,000 / 6,700 / 7,000 | 3,200 | Temperatures |
| Saito FG-90R3 | 3 | 80 / 150 / 170 | 1,000 / 6,700 / 7,000 | 3,200 | Temperatures |
| Seidel R 150 | 5 | 70 / 130 / 145 | 800 / 5,800 / 6,000 | 2,700 | All |
| Seidel R 225 | 5 | 70 / 130 / 145 | 800 / 5,300 / 5,500 | 2,500 | All |
| Seidel R 250 | 5 | 70 / 130 / 145 | 800 / 5,300 / 5,500 | 2,500 | All |
| Seidel R 400 | 5 | 70 / 130 / 145 | 800 / 4,400 / 5,000 | 2,200 | All |
| Seidel ST 7-160 | 7 | 70 / 130 / 145 | 800 / 5,800 / 6,000 | 2,700 | All |
| Seidel ST 7-250 | 7 | 70 / 130 / 145 | 800 / 5,300 / 5,500 | 2,500 | All |
| Seidel ST 7-70 | 7 | 70 / 130 / 145 | 800 / 6,000 / 6,300 | 2,800 | All |
| Seidel ST 770 | 7 | 70 / 130 / 145 | 800 / 6,000 / 6,300 | 2,800 | Temperatures |
| Seidel ST 9-90 | 9 | 70 / 130 / 145 | 800 / 6,000 / 6,300 | 2,800 | All |
| NGH GF150R5 | 5 | 70 / 130 / 145 | 800 / 6,200 / 6,500 | 2,900 | Temperatures |
| O.S. FR5-300 | 5 | 80 / 150 / 170 | 1,400 / 8,200 / 8,500 | 3,800 | Temperatures |
| O.S. FR7-420 | 7 | 80 / 150 / 170 | 1,100 / 6,700 / 7,000 | 3,200 | Temperatures |
| Other, 1 cylinder | 1 | 70 / 130 / 145 | 800 / 5,500 / 6,000 | 2,700 | All |
| Other, 2 cylinders | 2 | 70 / 130 / 145 | 800 / 5,500 / 6,000 | 2,700 | All |
| Other, 3 cylinders | 3 | 70 / 130 / 145 | 800 / 5,500 / 6,000 | 2,700 | All |
| Other, 4 cylinders | 4 | 70 / 130 / 145 | 800 / 5,500 / 6,000 | 2,700 | All |
| Other, 5 cylinders | 5 | 70 / 130 / 145 | 800 / 5,500 / 6,000 | 2,700 | All |
| Other, 6 cylinders | 6 | 70 / 130 / 145 | 800 / 5,500 / 6,000 | 2,700 | All |
| Other, 7 cylinders | 7 | 70 / 130 / 145 | 800 / 5,500 / 6,000 | 2,700 | All |
| Other, 8 cylinders | 8 | 70 / 130 / 145 | 800 / 5,500 / 6,000 | 2,700 | All |
| Other, 9 cylinders | 9 | 70 / 130 / 145 | 800 / 5,500 / 6,000 | 2,700 | All |

</details>

The temperatures for the Moki S 250 come from [this Moki page](https://rc.ekdahl.no/equipment/moki/250s.html). Each engine file says where its limits come from.

### Change the limits or add an engine

Each engine is a small file, `radial/engine/<make>/<engine>.jsn`. Copy one, give it a new name and change the values:

```json
{
    "name"      : "Moki S 250",
    "cylinders" : 5,
    "temp"      : { "normal": 90, "warning": 130, "critical": 140 },
    "rpm"       : { "low": 800, "warning": 4800, "critical": 5500, "power": 2500 },
    "ignition"  : { "amps": 3 },
    "source"    : "Where the limits come from"
}
```

`power` is the lowest RPM to expect at 70% throttle, and `amps` the highest normal ignition current. The limits must rise from low to critical. If a file cannot be used, the app says so and uses the limits of the Moki S 250 with 5 cylinders.

An update from Jeti Studio replaces the supplied files, so keep your own under a new name.

## How it works

### From files to screen and alarms

```mermaid
%%{init: {'theme':'base','themeVariables':{'primaryColor':'#ffb072','primaryTextColor':'#1b1b1f','primaryBorderColor':'#c2410c','secondaryColor':'#bae6fd','tertiaryColor':'#e2e8f0','lineColor':'#8b95a7','textColor':'#8b95a7','signalColor':'#8b95a7','signalTextColor':'#8b95a7','actorBkg':'#ffb072','actorBorder':'#c2410c','actorTextColor':'#1b1b1f','noteBkgColor':'#bae6fd','noteTextColor':'#1b1b1f'}}}%%
flowchart LR
    E["radial/engine/make/engine.jsn<br/>cylinders and limits"] --> R[radial.lua]
    B["batt/type.jsn<br/>battery voltages"] --> R
    T[Telemetry sensors] --> R
    S[Ignition switch and throttle] --> R
    R --> W[Full and small window]
    R --> A[Alarms]
    A --> V["Voice from sound/"]
    A --> H[Vibration]
    A --> M["Message = flight log"]
```

### Engine state

```mermaid
%%{init: {'theme':'base','themeVariables':{'primaryColor':'#ffb072','primaryTextColor':'#1b1b1f','primaryBorderColor':'#c2410c','secondaryColor':'#bae6fd','tertiaryColor':'#e2e8f0','lineColor':'#8b95a7','textColor':'#8b95a7','signalColor':'#8b95a7','signalTextColor':'#8b95a7','actorBkg':'#ffb072','actorBorder':'#c2410c','actorTextColor':'#1b1b1f','noteBkgColor':'#bae6fd','noteTextColor':'#1b1b1f'}}}%%
stateDiagram-v2
    [*] --> Stopped
    Stopped --> Starting: RPM rises
    Starting --> Running: RPM stays up
    Starting --> Stopped: Start failed
    Running --> IgnitionOff: Stops with ignition switch off
    Running --> EngineStopped: Stops with ignition switch on
    IgnitionOff --> Starting: Next start
    EngineStopped --> Starting: Next start
    IgnitionOff: Planned stop, silent
    EngineStopped: Alarm, engine stopped
```

### From reading to alarm

```mermaid
%%{init: {'theme':'base','themeVariables':{'primaryColor':'#ffb072','primaryTextColor':'#1b1b1f','primaryBorderColor':'#c2410c','secondaryColor':'#bae6fd','tertiaryColor':'#e2e8f0','lineColor':'#8b95a7','textColor':'#8b95a7','signalColor':'#8b95a7','signalTextColor':'#8b95a7','actorBkg':'#ffb072','actorBorder':'#c2410c','actorTextColor':'#1b1b1f','noteBkgColor':'#bae6fd','noteTextColor':'#1b1b1f'}}}%%
flowchart TD
    A[Sensor reading] --> B{Valid?}
    B -->|No, for 5 seconds| L[Sensor lost: told once]
    B -->|Yes| C{Above or below a limit?}
    C -->|No| Q[Silent]
    C -->|Yes| D{Has it lasted long enough?}
    D -->|No| Q
    D -->|Yes| E{Planned stop?}
    E -->|Yes| Q
    E -->|No| F[Message in the flight log]
    F --> G{Alarm sound switch off?}
    G -->|Yes| N[No sound or vibration]
    G -->|No| H["Voice, and vibration if critical<br/>or an ignition battery alarm"]
    H --> I{Critical and still there after 30 seconds?}
    I -->|Yes| F
```

## Good to know

- "Check ignition switch setup" means that the engine started while the ignition switch was off. The switch is probably reversed.
- The app only reads telemetry. It cannot control the engine, and it does not replace your own checks before flight.
- It is offered to the DC-24 and DS-24 family (hardware codes 678, 679, 3859, 3860 and 3866).
- Developers can run its simulated flights on a computer with `lua tests/radial_test.lua`.
