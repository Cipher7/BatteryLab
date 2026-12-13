# Instinct 2 stabilization

BatteryLab opens the Overview from live battery statistics, cycle metadata, and an optional cached summary. One view and one input delegate handle the four pages and their details. Overview and Glance never read historical chunks. The full widget registers collection and queues a deduplicated foreground observation when it opens.

History keeps at most 96 graph columns in an 864-byte buffer. Each occupied column stores observed extrema and an exact representative timestamp and battery reading for inspection. Empty columns remain gaps. Drain and Forecast share a streaming analytics result when the history and settings revisions match. An on-demand scan reads one day at a time, processes at most 24 records per slice and redraws on completion. The one-shot timer stops when the view is hidden. A calculation discards its result if the history or settings revision changes mid-scan.

The history writer stores packed day values directly. The reader accepts both the previous dictionary wrapper and the current byte array. Each record retains its original timestamp, reading precision and flags. Existing values are converted when a day is next written. A legacy day remains readable until it ages out. Sampling, recharge thresholds and fifteen-day retention keep their existing semantics.

The installed Instinct 2 profile specifies 65,536 bytes for widgets and 32,768 bytes each for background and glance. Simulated object-store reads of a full 128-record day retained about 1,120 bytes from the legacy wrapper and 920 bytes from the packed value. A read-specific guard accounts for transient work in addition to that retained value. Actual firmware memory limits and transient high-water marks require a watch measurement.

The diagnostic build adds `P10` runtime checkpoints and a matching debug map. Build it with `sh scripts/build-diagnostic.sh`. Consult [testing instructions](TESTING.md) for on-device logging. Keep the log and debug map local. The production candidate and diagnostic build are signed with the same external developer key.


Phase 10 keeps the same read reserve and delays the first history read to the one-shot calculation callback so snapshot objects do not share the first deserialization peak. The Day/Night calculation no longer needs a second current-day accumulator. The build output contains the current signed PRG and its symbol map. Preserve the existing filename and stored data when replacing a sideloaded version.
