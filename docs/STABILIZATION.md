# Memory and stabilization

BatteryLab opens Battery from live statistics, cycle metadata, and a small cached summary. Battery and glance do not read historical chunks. History, Drain, and Forecast load history as needed. One view and input delegate handle the primary pages and details. Hiding a view stops its one-shot timer and releases temporary page state.

History keeps at most 96 graph columns in an 864-byte buffer. Each occupied column records observed extrema and one representative timestamp and battery reading for inspection. Drain and Forecast share streaming results while the relevant history and settings revisions match. History processing reads one UTC day at a time and processes up to 24 records per production slice. A calculation discards its results if the history or settings revision changes mid-scan.

The foreground history reader checks a **3,072-byte reserve** before deserializing a chunk. In earlier simulator measurements, reading a full 128-record day retained about 1,120 bytes for the legacy wrapper and 920 bytes for the packed value. The reserve accounts for transient work in addition to the retained value. An interrupted or memory-limited scan can show a partial History view or ask the user to reopen the page.

## v0.1 evidence

The installed Instinct 2 profile specifies 65,536 bytes for widgets and 32,768 bytes each for background and glance. In the constrained 61,248-byte foreground simulator pool, the v0.1 interface completed 100 full-history navigation cycles. Free memory after cleanup settled at 5,392 bytes. A separate four-cycle instrumented probe, paced like the production build, recorded a minimum of 3,488 bytes free at page completion. These are sampled simulator measurements. Firmware overhead and peak allocations on an actual watch remain unmeasured.

The production build excludes test fixtures, preview resources, and instrumentation. Optional diagnostic builds add memory checkpoints and can affect capacity and timing. See [validation and logging](TESTING.md).
