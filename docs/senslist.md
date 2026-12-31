[← All apps](../README.md)

# Is your turbine missing? Send feedback with `senslist.lua`

Support for a turbine is driven entirely by small JSON files (see [Configuration model](ecu.md#configuration-model)). The one thing the developer cannot guess is **how your converter/ECU exposes its telemetry on Jeti**: which sensor parameter is RPM, which is EGT, and what each numeric status code means. `senslist.lua` captures exactly that from your own transmitter, so you can send it to the developer and get your turbine added without writing any code.

```mermaid
%%{init: {'theme':'base','themeVariables':{'primaryColor':'#ffb072','primaryTextColor':'#1b1b1f','primaryBorderColor':'#c2410c','secondaryColor':'#bae6fd','tertiaryColor':'#e2e8f0','lineColor':'#8b95a7','textColor':'#8b95a7','signalColor':'#8b95a7','signalTextColor':'#8b95a7','actorBkg':'#ffb072','actorBorder':'#c2410c','actorTextColor':'#1b1b1f','noteBkgColor':'#bae6fd','noteTextColor':'#1b1b1f'}}}%%
flowchart LR
    A[Your turbine, ECU and converter] -->|Jeti telemetry| B[Transmitter]
    B --> C[senslist.lua]
    C -->|F5| D["Apps/*.jsn discovery files"]
    D --> E[GitHub issue]
    A -.->|status codes noted by hand| E
    E --> F[Developer adds converter, turbine and status JSON]
    F --> G[New turbine selectable in the ECU app]
```

> [!NOTE]
> `senslist.lua` only **reads** telemetry. It never sends commands to the ECU or the turbine.

> [!WARNING]
> Run the turbine only under your normal safety procedures while collecting status codes.

## What you need

- the transmitter with the ECU/converter connected and telemetry visible in the Jeti telemetry sensor list
- **SensorList** (`senslist.lua`), installed with [Jeti Studio from this repository](../README.md#-install-with-jeti-studio) or copied by hand
- a way to read files from the transmitter afterwards (SD card reader, USB, or the Jeti Studio file browser)

<p align="center"><img src="../senslist/docs/setup.jpg" alt="SensorList showing sensors and values" width="400"></p>

## Step by step

1. **Install SensorList** with [Jeti Studio](../README.md#-install-with-jeti-studio), or copy `senslist.lua` into the `Apps/` folder on the transmitter (it does not need compiling, and it is only a temporary tool).
2. **Add the app**: Menu → Applications → User applications → add **SensorList**.
3. **Power the ECU and converter first** and check that its sensors show up in the transmitter's telemetry sensor list. If it shows `No sensors found`, press **F1** once the ECU is online.
4. **Open Menu → Applications → SensorList.** Every telemetry group is shown as a `--- header ---` followed by one row per parameter:

   ```text
   P2  EGT        634 °C
   P8  RPM        0 ? rpm
   ```

   - `P<n>` is the sensor **param number** the developer needs
   - a trailing `?` means the sensor is not reporting valid data yet
   - the values are read when you press **F1** (Refresh)
   - **Up/Down** scrolls when there are more rows than fit on screen
5. **Make the values move.** Turn the turbine over, change throttle, and let the ECU step through its states while you press **F1** and watch the rows. Values that never change, or that stay `?`, tell the developer which parameters your converter does not provide.
6. **Record the status codes by hand, or attach the manufacturer's documentation.** `senslist.lua` shows the raw numeric status value but not its meaning. If the manufacturer of your telemetry sensor or converter publishes a document listing the status codes, attach that instead (or as well) and you can skip the manual table. Otherwise, each time the turbine changes state, write down the number from the status row and the name the ECU or its manual gives that state (for example `9 = Burner on`). Also note error/failure codes if your ECU can produce them safely, for example from its manual or by triggering them on the bench.
7. **Press F5** to save the discovery files. You get one file per sensor group at `Apps/<sensor label>.jsn` (existing files with the same name are overwritten). Press F5 while the turbine is running if you can, so the values and `max` fields in the files are realistic.
8. **Copy the `Apps/*.jsn` files** off the transmitter. Only the files for your ECU/converter sensor group are needed, not unrelated sensors such as RX or battery telemetry.
9. **Send the feedback** (see below).
10. **Remove `senslist.lua`** from the transmitter when you are done to free memory.

## What to send

Open a GitHub issue at <https://github.com/thomasekdahlN/jeti/issues> titled `New turbine support: <make> <model>`, and attach the files. Include:

| Item | Example |
| --- | --- |
| Turbine make and model | `Kingtech K-100G4`, `JetCat P100-RX` |
| ECU / converter | `V-Speak`, `Digitech`, `CB Electroniks`, `Xicoy`, own build |
| ECU firmware version, if known | `v2.4` |
| Transmitter model and `ecu.lc` or `ecu_16.lc` | `DS-24 II`, `ecu.lc` |
| The `Apps/<sensor label>.jsn` file(s) from F5 | attached |
| Status code table, or the manufacturer's status code documentation | see below |
| Whether fuel counts **down** (remaining) or **up** (consumed) | `fuel starts at tank size and goes down` |
| Turbine data sheet or manual with limits | RPM min/max, EGT max, pump voltage limits, link or PDF |
| A debug console log, if the ECU app shows `Err` | photo of the CMD screen |

Status code table, one line per state you saw:

```text
Code  ECU says
 -3   Timeout
  0   Off
  3   Cooling
  4   Ready
  9   Burner on
 20   Running
```

If the ECU app is already running with the closest existing turbine and logs `Unknown status code: <n>`, include those `<n>` values too. They are exactly the codes missing from the converter's `statusmap`.

## What the developer does with it

```mermaid
%%{init: {'theme':'base','themeVariables':{'primaryColor':'#ffb072','primaryTextColor':'#1b1b1f','primaryBorderColor':'#c2410c','secondaryColor':'#bae6fd','tertiaryColor':'#e2e8f0','lineColor':'#8b95a7','textColor':'#8b95a7','signalColor':'#8b95a7','signalTextColor':'#8b95a7','actorBkg':'#ffb072','actorBorder':'#c2410c','actorTextColor':'#1b1b1f','noteBkgColor':'#bae6fd','noteTextColor':'#1b1b1f'}}}%%
sequenceDiagram
    actor U as You
    participant S as senslist.lua
    actor D as Developer
    participant R as Repository
    U->>S: Open SensorList with ECU online
    S-->>U: Sensor groups, param numbers, live values
    U->>S: F5
    S-->>U: Apps/label.jsn written
    U->>D: Issue with files, status code table, turbine info
    D->>R: converter config.jsn with sensormap and statusmap
    D->>R: turbine preset and status JSON
    D-->>U: New release or a test build
    U->>D: Reports if it works on the real turbine
```

You do not need to understand the JSON. If you would like to add the config yourself, the [technical reference](ecu.md#from-senslistlua-output-to-a-converter-config) explains each step.
