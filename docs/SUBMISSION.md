# Garmin Connect IQ submission

BatteryLab v0.1 is a free, offline widget targeting the Garmin `instinct2` profile. Submit the complete **`build/BatteryLab.iq`** archive through the [Garmin Connect IQ submission flow](https://developer.garmin.com/connect-iq/submit-an-app/). Garmin validates the archive before opening the listing form. Keep the archive intact.

| Local artifact | Purpose |
| --- | --- |
| `build/BatteryLab.iq` | Upload to the Connect IQ Store. It contains the SDK-generated manifest, signing metadata, and the programs for the supported hardware entries. |
| `build/BatteryLab-production.prg` | Sideload on the watch for testing. |
| `build/BatteryLab-production.prg.debug.xml` | Retain locally for the exact sideloaded build. |

To regenerate the Store archive, run `sh scripts/package.sh` from the repository root with the SDK and the existing external signing key configured. Keep the application UUID and signing key for future updates. See [Garmin’s developer key guidance](https://developer.garmin.com/connect-iq/connect-iq-basics/getting-started/).

## Instinct 2 simulator screenshots

Run `sh scripts/showcase.sh normal` from the repository root to open an interactive BatteryLab with four days of synthetic observations. Pass `charging`, `insight`, or `learning` to switch scenarios. The script uses the active Connect IQ SDK and the existing signing key configuration. It starts a new simulator session for each launch.

Run `sh scripts/showcase.sh capture` on macOS to save native 176 × 176 PNGs and return to the interactive Battery overview. The capture command uses **File → Save Screen Capture**. macOS may ask for permission to control System Events and the simulator. To capture manually, use the simulated **MENU** and **ABC** buttons to move between pages, **GPS** to open a detail, and **SET** to return. On Battery, **GPS** opens Insight. On Drain, it opens **BY TIME**.

The exported images go in `images/` with originals in `.private/store-assets/screenshots/`. Pass a scene after `capture` to export only that scene, for example `sh scripts/showcase.sh capture charging`. The overview’s synthetic top-up excludes its charging interval from the Drain coverage calculation. The complete 24-hour Drain screenshot uses a separate fixture with its top-up outside that window. The simulator's native Instinct 2 glance host masks part of the selected glance, so its captured frame needs review before listing use.

The showcase runs the production view, history and analytics code against synthetic observations under a separate simulator app ID. The foreground showcase uses the simulator's watch-app host to accommodate the fixture writer. The glance uses the widget host. Showcase builds are excluded from the Store package. Upload only `build/BatteryLab.iq`.

## Checklist before upload

1. Follow the [watch acceptance checklist](TESTING.md#watch-acceptance) using the exact v0.1 sideload build. Keep app storage intact when replacing a previous sideload. Record the watch model, firmware, and build checksum.
2. Use the compatibility shown by the SDK export and Garmin's upload validation. The current export contains entries for `006-B3888-00` and `006-B4071-00` under `instinct2`. The physical target for this build is Instinct 2 Solar. Avoid claiming that the other hardware entry was physically tested.
3. For the listing, use **BatteryLab**, version **0.1** where the form asks for it, and indicate that no payment is required. Explain the **Background** permission, the local history, and the limits of battery estimates. Add representative screenshots and an accurate, reachable support contact.
4. Make the [BatteryLab privacy notice](PRIVACY.md) available to users. Use a public URL you control if Garmin asks for one. Review the final listing, assets, and compatibility against [Garmin’s app review guidelines](https://developer.garmin.com/connect-iq/articles/app-review-guidelines/Overview.html).

The SDK export and local checks do not establish Store approval. Physical-device acceptance and battery overhead are still pending. The artifacts and documentation can be prepared locally before the watch check.
