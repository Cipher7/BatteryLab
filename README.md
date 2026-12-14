# BatteryLab

BatteryLab is a free, offline Connect IQ widget for tracking battery use on the Garmin Instinct 2. It reads information the watch already collects and keeps its observations on the watch. **v0.1** was built and tested with Connect IQ SDK 9.3.1 on the `instinct2` profile. The signed build targets Instinct 2 Solar for physical follow-up.

## On the watch

From the glance, press **GPS** to open the widget. Use **UP/DOWN** to cycle through the four pages, **GPS** to open a detail, **BACK** to return, and **MENU** to open BatteryLab settings. The full widget and its settings use white text on black. Garmin controls the glance appearance.

| Page | What it shows |
| --- | --- |
| **Battery** | Current battery, estimated runtime, and the estimate’s status or Garmin attribution. **Plugged** is approximately how long ago the watch was first observed on external power. **Today** is the supported external charge gain for the current local day, in percentage points. `N/A` means the available readings do not establish a value. |
| **History** | Stored readings, gaps, and signed net change between the first and last plotted readings. In the inspector, **UP/DOWN** moves between recorded points and **GPS** cycles the 24-hour, 3-day, 7-day, and 15-day windows. |
| **Drain** | Observed loss across eligible discharge intervals. With partial coverage, the bar shows the portion of the last 24 hours that contributed evidence. **GPS** opens **BY TIME** for day and night rates. Press **GPS** again for the activity completion marker. |
| **Forecast** | Estimated remaining runtime, time to the configured charge target, and Garmin’s estimate where available. A provisional or limited forecast shows **Low confidence**. |

The default sampling interval is 20 minutes. **MENU** also offers 60-minute saver mode, a confirmed two-hour 5-minute diagnostic mode, activity markers, charge settings, night hours, and a confirmed history reset. **MENU → Data** shows the age of the latest recorded sample, the age and count of saved background samples, the current interval, and the cycle age when known.

## Build and install

Install the Connect IQ SDK, the Instinct 2 device profile, and Java. Keep the developer signing key outside the repository. Put Java on `PATH` and set `CONNECTIQ_SDK` to the SDK root if the script cannot use Garmin’s macOS SDK configuration.

```sh
export CONNECTIQ_KEY=/path/to/your/developer_key
sh scripts/build.sh -r -l 0 -w --build-stats 0
sh scripts/test.sh
```

Start the Connect IQ simulator before running the tests. The build produces `build/BatteryLab-production.prg` and its matching `.prg.debug.xml`. For the Garmin Developer upload, run `sh scripts/package.sh` and use `build/BatteryLab.iq` after the watch acceptance checks. See the [Store submission guide](docs/SUBMISSION.md) and [validation guide](docs/TESTING.md).

To upgrade a sideloaded copy, back up the existing PRG and replace it in `GARMIN/APPS` under its **current filename**. Preserve application storage, safely eject, and open BatteryLab. Garmin may defer background callbacks. Check **MENU → Data** and History after leaving BatteryLab closed through a sampling interval.

## Validation and limits

The v0.1 interface passed **76 simulator tests**, **100 full-history navigation cycles**, and **50 view lifecycle checks**. Physical readability, background cadence, watch memory and storage use, and battery overhead still need validation. The design target of at most 0.1 percentage points of additional drain per day remains unmeasured.

BatteryLab requests only the Background permission. It does not use the network, activate GPS or sensors, or send telemetry. Predictions assume comparable future use. An activity marker records completion and cannot establish workout duration or exact battery loss.

See the [privacy notice](docs/PRIVACY.md), [interface and controls](docs/UI.md), [core architecture](docs/core.md), [analytics](docs/ALGORITHMS.md), [memory and stabilization](docs/STABILIZATION.md), [validation](docs/TESTING.md), and the [changelog](CHANGELOG.md). The source and original assets are available under the [MIT License](LICENSE).
