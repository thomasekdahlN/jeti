[← All apps](../README.md)

# Speed warning

Helps you fly at a safe speed. It tells you by voice, message and vibration when you are flying too fast or too slow, and when you have take-off speed. It needs a speed sensor.

<p align="center"><img src="../speedwar/docs/setup.jpg" alt="The setup menu of Speed warning" width="400"></p>

## What it warns about

| Warning | When | Repeats |
| :--- | :--- | :--- |
| Over speed | Faster than the limit | Every 5 seconds while too fast |
| Minimum safe speed | Slower than the limit, after having been faster | Once, until you have been faster again |
| Stall speed | Slower than the limit, after having been faster | Once, until you have been faster again |
| Take off speed | You reach the speed | Again after 10 seconds below it |

The two low-speed warnings stay quiet on the ground before take-off. They sound once on landing, when you slow down.

## 📥 Installation

Install **Speed warning** with [Jeti Studio from this repository](../README.md#-install-with-jeti-studio), or copy `speedwar.lc` and the `speedwar/` folder to `Apps/` on the transmitter.

## Setup

1. Add the app under Applications → User Applications, and open **Speed warning**.
2. Select the speed sensor. The limits are in the unit of that sensor, shown below the sensor.
3. Set the limits you want. `0` turns a warning off, and all are off to begin with.
4. For each warning, you can pick a sound file from the `Audio/` folder and turn vibration on. The app has no sounds of its own.
5. Optional: select a **silence switch**. It turns off sound and vibration. Messages are still shown and written to the flight log.

> [!IMPORTANT]
> Updating from an older version: your sensor, limits and sounds are kept. Check the vibration boxes, as older versions could mix them up. The silence switch did not work before and does now.

> [!WARNING]
> The warnings are an aid. The speed from a pitot tube or GPS can be wrong, and GPS speed is not airspeed.
