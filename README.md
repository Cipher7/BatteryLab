# BatteryLab

BatteryLab is a free, offline Connect IQ battery-history widget for the Garmin Instinct 2. It reads existing system battery statistics; it does not turn on sensors or require a phone connection.

## On the watch

The four pages are **Overview**, **History**, **Drain**, and **Forecast**. From the glance, press GPS to open the widget. Use UP/DOWN to change pages and GPS to open a detail. BACK returns. In History inspection, UP/DOWN selects a recorded point and GPS cycles the 24-hour, 3-day, 7-day, and retained-history presets. The plot fits short histories and shows signed net change between the endpoints.

Drain reports how much valid discharge time was available in the last 24 hours. Partial drain is labeled separately. Drain detail shows hourly rates for configured day and night periods, and GPS opens the latest activity completion marker. From MENU, open **Data** to check the age of the latest saved sample, the last saved temporal sample, the temporal save count, and the current interval. Known cycle age appears there.

Settings include 20-minute balanced sampling, 60-minute saver sampling and a confirmed 5-minute diagnostic mode that expires after two hours. Activity markers, recharge and forecast targets, local night hours, and manual reset are also available. A confirmed reset completes on the next background sample.

Overview keeps Learning, personalized forecast, and Charging separate. A provisional estimate can appear before enough coverage exists for comparable 24-hour drain. The glance reserves personalized estimates for established evidence and labels Garmin's device estimate independently. Forecasts assume comparable future usage. Battery readings and callback times are observations. Activity completion markers do not establish workout duration or exact battery loss.


## Build and install

Install the Connect IQ SDK, Instinct 2 device profile, Java, and a developer signing key outside this repository. Set `CONNECTIQ_SDK` to the SDK root on systems without Garmin's macOS `current-sdk.cfg`; put Java on `PATH`. SDK 9.3.1 is the currently tested version.

```sh
export CONNECTIQ_KEY=/path/to/your/developer_key
sh scripts/build.sh -r -l 0 -w --build-stats 0
sh scripts/test.sh   # start the Connect IQ simulator first
sh scripts/package.sh  # optional Store export
```

The signed production candidate is `build/BatteryLab-production.prg`; `sh scripts/build-diagnostic.sh` (Python 3 required) creates a separately signed, checkpoint-instrumented `build/BatteryLab-diagnostic.prg`. Running the package script creates `build/BatteryLab.iq` for the current source. Test binaries and logs go to ignored local test artifacts, keeping `build/` for current release artifacts and matching debug metadata. The installed SDK's level-1 type checker exhausts a 4 GB Java heap on this project, so these scripts use level 0 and rely on compiler, unit, simulator, and review checks. The package script builds from a temporary copy of public sources to avoid placing local workspace paths in the export's debug map.

For local installation, replace the existing PRG in `GARMIN/APPS` under its current filename, keep the stored app data, safely eject, and open BatteryLab. Garmin may delay or skip background callbacks. Reopen after a sampling interval and check History and **MENU → Data** to verify a newer saved observation. A Store export is optional.

## Privacy and limits

The manifest targets Instinct 2 and requests only the Background permission. BatteryLab has no network, GPS, sensor activation, accounts, ads, payments, or telemetry. Bounded battery observations and activity completion markers stay in the watch's local app storage. The UI has no battery-health or per-sensor power estimate. Physical watch memory, callback behavior, layout, storage use, and battery overhead remain to be validated. The overhead goal of 0.1 percentage points per day has not been measured or established.

See [stabilization notes](docs/STABILIZATION.md), [core architecture](docs/core.md), [analytics](docs/ALGORITHMS.md), [interface](docs/UI.md), [validation](docs/TESTING.md), and [changelog](CHANGELOG.md). Source and original assets are available under the [MIT License](LICENSE).
