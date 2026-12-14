# Core architecture

BatteryLab requests only Connect IQ Background permission. Opening the widget reads existing `System.getSystemStats()` values and queues a foreground observation. Temporal callbacks process observations using actual device time. The default interval is 20 minutes. Saver mode uses 60 minutes. The 5-minute diagnostic mode restores the previous interval after two hours. Activity completion markers store the callback time and available sport or subsport classification.

## Bounded storage

A sample occupies seven packed bytes: four for signed Unix seconds, two for battery level in hundredths of a percentage point, and one for flags. The flags identify external power, foreground origin, an edge, or a possible missed recharge. The encoded resolution does not imply sensor accuracy.

The history ring has 17 UTC-day slots and allows up to 128 records per slot. A full slot preferentially thins ordinary records. The reader accepts packed byte arrays and legacy wrapped day values. The foreground inbox holds up to 32 records per day across 17 slots. The raw capacities are 15,232 bytes for history and 3,808 bytes for the inbox, excluding object-store overhead. At an uninterrupted 20-minute cadence, 15 days would contain about 1,080 readings or 7,560 packed bytes. Actual firmware can defer or skip observations.

The foreground owns inbox writes. The background service owns canonical history, charge and cycle metadata, and activity markers. Each collection callback checks up to two inbox slots and merges up to eight pending readings. Older overlapping readings can be skipped to preserve chronology. Activity markers are capped at 32. History is bounded by a rolling 15-day cutoff and the current tracking segment. The writer can salvage valid records from a partial chunk, and metadata recovery can recover a newer observation from the current or previous day after an interrupted write.

## Charging and sampling status

**Plugged** is elapsed time from the first stored observation of the most recent connected session. On observed disconnection, a gain meeting the configured threshold of 3, 5, or 10 percentage points starts a new discharge cycle. The default is 5 points. A smaller top-up preserves history. An unplugged rise of at least 5 points over at least an hour can mark a possible missed recharge without clearing history.

**Today** tallies gains above the connected session’s previous peak when consecutive observations confirm external power within a supported interval on the same local day. The timestamp and daily accumulator survive a meaningful recharge that clears the discharge history. Gains that cross midnight or occur outside an observed connected interval are excluded. An unavailable date, offset, or evidence state shows `N/A`. A zero requires sufficiently recent, continuous coverage under the charging accumulator’s rules.

**MENU → Data** is read-only. **BG** and **Saved** refer to committed temporal observations. Foreground or activity observations can be newer, and a deduplicated callback does not increase **Saved**. A confirmed **Erase** request is applied by the background service.

## Analytics handoff

Foreground analytics streams the selected history and writes a compact versioned summary. The summary is checked against history revision, latest observation, cycle, and settings. Battery and glance use the summary and current battery level without scanning history. See [analytics](ALGORITHMS.md) and [memory and stabilization](STABILIZATION.md).
