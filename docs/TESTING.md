# Validation and diagnostics

## Simulator checks

Start the Connect IQ simulator with the `instinct2` device profile installed, then run `sh scripts/test.sh`. Configure the SDK and external signing key as described in the [README](../README.md#build-and-install).

The v0.1 interface passed 76 simulator tests, including storage recovery, retention, sampling-mode expiry, charging, coverage, forecast calculations, navigation, and native text bounds. Separate probes exercised 100 full-history navigation cycles and four detailed cycles at production pacing. The suite also opened and cleaned up 50 simulated view instances. Those runs used synthetic data. Physical visual acceptance, background callback cadence, watch memory and storage use, and battery overhead remain separate checks.

## Watch acceptance

1. Back up the installed PRG. Replace it under the existing filename in `GARMIN/APPS`, preserve application storage, and safely eject. Keep the previous PRG and its matching debug map for rollback.
2. Confirm **MENU → About** shows **v0.1**. Check Battery at normal viewing distance and verify the dark settings, glance, History gaps and cursor, partial Drain, **BY TIME**, and Forecast.
3. Compare **MENU → Data → BG** and **Saved** before and after leaving BatteryLab closed through a normal sampling interval. Check History for a new timestamp. If firmware defers the callback, wait longer and record the observed interval. Reopen after a restart to check persistence.
4. During ordinary use, check a minor top-up and a recharge that meets the configured cycle-reset threshold. Check that **Plugged** and **Today** reflect supported observations. Try an ordinary recorded activity and look for its completion marker.
5. If a view clips or the app fails, record the watch firmware, exact page, button sequence, approximate time, and installed PRG checksum. Keep personal measurements and diagnostic logs private.

## Diagnostic build and Store export

Run `sh scripts/build-diagnostic.sh` when a separate instrumented build is useful. It requires Python 3 and produces `build/BatteryLab-diagnostic.prg` with a matching map. Its checkpoint records use the `P10` prefix as a log label. Use the map from the exact installed build to interpret addresses.

For on-watch logging, install the diagnostic PRG under the current filename and create an empty matching text log in `GARMIN/APPS/LOGS`. For `BatteryLab.prg`, create `BatteryLab.TXT`. If available, also copy `CIQ_LOG.YAML`, `.YML`, or `.TXT` from that directory. Preserve app storage and switch back to production after collecting evidence. Keep diagnostic files outside the production artifact directory when finished.

The optional `sh scripts/package.sh` command builds `build/BatteryLab.iq` from a temporary copy of the source. For Garmin’s upload file and acceptance steps, see the [Store submission guide](SUBMISSION.md). SDK 9.3.1 is tested with compiler level 0 for this project.

## Battery benchmark

Alternate repeated multi-day periods with BatteryLab absent and present at 20-minute sampling under similar conditions. Keep the watch face, firmware, backlight, Pulse Ox, Bluetooth, activity, temperature, solar exposure, and starting charge range comparable. Record actual elapsed hours and battery percentages at both endpoints. Calculate daily drain as `(start − end) × 24 / elapsed hours` in percentage points per day. Compare the resulting rates and their variation. The design target is at most 0.1 additional percentage points per day. It has not been measured on a physical watch.
