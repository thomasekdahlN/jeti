[← All apps](../README.md)

# Radial Dashboard

Monitors the temperature of every cylinder and the RPM on a radial engine with **1 to 7 cylinders**. It stays silent until something is wrong, and then tells you by voice, message and vibration. The default limits are made for the **Moki S 250**.

<p align="center">
  <img src="../assets/radial-demo.gif" alt="A flight from engine start to planned stop, with an RPM warning and an overheating cylinder" width="480"><br>
  <em>A simulated flight in the Jeti DC-24 emulator, from engine start to planned stop</em>
</p>

## What you see

<p align="center">
  <img src="../radial/docs/cylinders-3.jpg" alt="Three cylinders" width="400">
  <img src="../radial/docs/cylinders-7.jpg" alt="Seven cylinders" width="400">
</p>

- **The engine at a glance**, seen from the front with cylinder 1 at 12 o'clock and the others counted counter clockwise. The drawing follows the number of cylinders you choose.
- **Each cylinder** shows its temperature now, with the highest value beside it.
- **Colors:** 🟦 cold, 🟩 normal, 🟨 warning, 🟥 critical with a flashing outline. Grey means that the sensor is lost. An outline only means that no sensor is selected.
- **RPM** now, highest and lowest, and the engine state.
- **Two windows:** "Radial Dashboard" (full screen) and "Radial small".

<p align="center">
  <img src="../radial/docs/alarm.jpg" alt="Cylinder 3 warning, cylinder 4 critical, cylinder 5 cold, RPM warning" width="400">
  <img src="../radial/docs/small.jpg" alt="The small window" width="400">
</p>

## What it warns about

| Alarm | When |
| :--- | :--- |
| Cylinder temperature | Above the warning or critical limit for 2 seconds |
| High RPM | Above the warning or critical limit for 2 seconds |
| Low RPM | Below the low limit for 2 seconds while the engine runs |
| Engine stopped | The engine stops without the ignition switch being turned off |
| Sensor lost | A sensor gives no valid data for 5 seconds |
| Telemetry lost | All sensors are lost. Repeated up to 5 times |

Critical temperature, high RPM and low RPM alarms repeat every 30 seconds for as long as they last. Every alarm is given as a transmitter message, which Jeti writes to the flight log.

After a planned stop, temperature alarms wait 10 minutes, because the cylinders get warmer for a while when the engine stops.

## 📥 Installation

### Option 1: Install with Jeti Studio from this repository (recommended)

1. Follow [Install with Jeti Studio](../README.md#-install-with-jeti-studio) to add this repository to Jeti Studio. This is only needed once.
2. Connect the transmitter to your computer.
3. Choose **Radial Dashboard** in the app list and install it. All files the app needs are copied.

### Option 2: Manual file copy

Copy `radial.lc` and the full `radial/` folder to `Apps/` on the transmitter.

## Setup

<p align="center">
  <img src="../radial/docs/sensors.jpg" alt="Number of cylinders and sensor selection" width="400">
  <img src="../radial/docs/limits.jpg" alt="Alarm limits" width="400">
</p>

1. Turn the model on so that the sensors are detected, and add the app under Applications → User Applications.
2. Open **Radial Dashboard** and choose the **number of cylinders** (5 by default). The rest of the menu follows it.
3. Select the RPM sensor. If there is only one, it is already selected.
4. Select a temperature sensor for each cylinder. Leave cylinders without a sensor at `---`.
5. Select the **ignition switch**, where on means that the engine can run. Without it, every engine stop gives an alarm.
6. Optional: select a switch that turns off alarm sound and vibration. Messages are still shown.
7. Add the **Radial Dashboard** or **Radial small** window to the displayed telemetry.

If you reduce the number of cylinders, the sensor choices for the removed ones are kept in case you change it back.

## Default limits

| | Normal from | Low | Warning | Critical |
| :--- | :---: | :---: | :---: | :---: |
| Cylinder temperature | 90 °C | – | 130 °C | 140 °C |
| RPM | – | 800 | 4,800 | 5,500 |

> [!IMPORTANT]
> These limits are for the Moki S 250. For any other engine, set them from the engine's own manual. Temperatures also depend on where the sensors are mounted.

## Good to know

- "Check ignition switch setup" means that the engine started while the ignition switch was off. The switch is probably reversed.
- The app only reads telemetry. It cannot control the engine, and it does not replace your own checks before flight.
- It is offered to the DC-24 and DS-24 family (hardware codes 678, 679, 3859, 3860 and 3866).
- Developers can run its simulated flights on a computer with `lua tests/radial_test.lua`.
