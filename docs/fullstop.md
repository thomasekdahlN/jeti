[← All apps](../README.md)

# Full Stop

Makes a "full stop" signal, for example to stop an engine, that you can only trigger when the throttle is at idle. It protects against stopping the engine by touching a switch in flight.

The app is in the file `fullstopp.lua`.

<p align="center"><img src="../fullstopp/docs/setup.jpg" alt="The setup menu of Full Stop" width="400"></p>

## How it works

```mermaid
%%{init: {'theme':'base','themeVariables':{'primaryColor':'#ffb072','primaryTextColor':'#1b1b1f','primaryBorderColor':'#c2410c','secondaryColor':'#bae6fd','tertiaryColor':'#e2e8f0','lineColor':'#8b95a7','textColor':'#8b95a7'}}}%%
stateDiagram-v2
    [*] --> Off
    Off --> Ready: Throttle at idle, switch off
    Ready --> FullStop: Switch on
    Ready --> Off: Throttle raised
    FullStop --> Off: Throttle raised
    FullStop --> Ready: Switch off (normal switch only)
```

- To stop: throttle to idle, then turn the switch on. A switch that is already on does nothing.
- To cancel: raise the throttle above idle.
- With a **momentary** switch (spring), the stop stays on after you let go.
- With a **normal** switch, the stop ends when you turn it off.
- If a switch or stick is not selected, the output is always off.

## 📥 Installation

Install **Full Stop** with [Jeti Studio from this repository](../README.md#-install-with-jeti-studio), or copy `fullstopp.lc` and the `fullstopp/` folder to `Apps/` on the transmitter.

## Setup

1. Add the app under Applications → User Applications, and open **Full stop**.
2. Select the **full stop switch**. "On" must be the position that should stop.
3. Turn **Momentary switch** off if your switch stays where you put it.
4. Select the **throttle stick**. Idle must read 0% and full throttle 100% at the bottom of the screen. Reverse it when you select it if not.
5. Set how low the throttle must be. The default is below 10% of the stick travel.
6. The app gives an output called **Full stop** (`C01`). Assign it in your model to what should stop the engine, for example the throttle cut.

> [!WARNING]
> **Test on the ground with the engine off before you use it**, and again after any change to the model. Check the servo or ECU signal, not only the app. It does not replace your normal way of stopping the engine.

> [!IMPORTANT]
> Updating from version 0.2: "10%" used to mean about 55% of the stick travel. It now means 10%. Check the value and the momentary setting, and test again.
