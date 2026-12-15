# Wattline

A native macOS menu bar monitor for Apple silicon MacBooks. See how much power reaches your Mac, how much it uses, and how much actually goes into the battery.

<p align="center">
  <a href="docs/screenshots/Power.png"><img src="docs/screenshots/Power.png" width="32%" alt="Power view with a five-minute graph and a 15.2 W charging rate"></a>
  <a href="docs/screenshots/Health.png"><img src="docs/screenshots/Health.png" width="32%" alt="Health view showing cycle count, current capacity, and pack records"></a>
  <a href="docs/screenshots/Charger.png"><img src="docs/screenshots/Charger.png" width="32%" alt="Charger view showing the selected 12 V, 2.5 A profile"></a>
</p>

In the Power screenshot, a 30 W charger delivers **28.9 W**. The Mac uses **13.7 W**, leaving **15.2 W** for the battery. The dip below zero shows a moment when the battery supplied extra power even though the charger stayed connected.

## Build and run

Requires Apple silicon, macOS 14 or later, and the Xcode Command Line Tools. Tested on a 14-inch MacBook Pro running macOS 27.2.1.

```sh
git clone https://github.com/markuskreitzer/wattline.git
cd wattline
./build.sh ./Wattline.app
open ./Wattline.app
```

The build script signs the app locally. This build has no Apple notarization. Wattline runs in the menu bar and leaves the built-in battery indicator and charging settings alone.

## Using Wattline

- **Click** the battery icon to open the panel. **Right-click** to toggle watts alongside the percentage.
- **Power** lets you graph Input, Mac use, or Battery over one minute to one hour. Positive battery watts mean charging. Negative watts mean discharging.
- **Health** shows Apple's maximum capacity estimate, charge cycles, remaining and full capacities, and temperature records.
- **Charger** shows the selected voltage and current, other available profiles, actual input readings, and the independent system power meter.
- **Gear menu** offers an icon-only display, percent, percent with watts, or percent with time.

## How the readings work

Wattline reads battery voltage and current through AppleSMC and multiplies them to get signed battery power. It estimates Mac use by subtracting that power from adapter input. The Charger view also shows an independent system reading, which can differ as the sensors update at different times.

The panel samples every two seconds while open and about every twelve seconds while closed. The top readings use a short average. The graph shows individual samples. The charge trend uses up to fifteen minutes of capacity readings. Time to full or empty comes from the controller and can change with workload.

Sensor availability varies across Macs and macOS versions. Wattline falls back to macOS telemetry when direct readings are unavailable. See the [measurement guide](docs/guide.txt) for details.

## Privacy

Wattline reads hardware data locally. It makes no network requests, installs no privileged helper, and keeps up to one hour of graph history in memory. Only your menu bar display preference persists across launches.

## Tests

Run the sensor and state checks on a Mac with an internal battery.

```sh
clang -c Meter.c -o Meter.o
swiftc -import-objc-header Meter.h Sensors.swift Tests.swift Meter.o -o Check
./Check
```

## Credits

The [Omarchy power panel](https://github.com/omacom/omarchy/tree/quattro/shell/plugins/panels/power) inspired the interface. The registry reader adapts code from Isaac Olson’s [BatteryBar](https://github.com/isolson/BatteryBar/blob/3d1f06e57afe92d444d15ab2ec1239fe1a01de3d/BatteryBar/Model/BatteryService.swift) under its [MIT license](BatteryBar-LICENSE.txt). The [macOS 27 battery notes](https://github.com/XBTDMT/xbt-battery/blob/main/docs/MACOS-27.md) and [Apple silicon sensor reference](https://github.com/sebhildebrandt/macos-smc/blob/main/docs/smc-keys.md) document the hardware interfaces.
