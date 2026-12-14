# BatteryLab analytics

## Observations and coverage

Each packed record holds a real timestamp, battery level to the stored centipercent resolution, and state flags. The resolution describes the encoding. The system battery level is itself an estimate. The forecast reads the current tracked segment, bounded by the latest known meaningful recharge and the rolling 15-day cutoff. Identical duplicates are ignored. Clock reversals, conflicting boundaries, future readings, unknown flag bits, external power, charge edges, suspected recharge and unsupported gaps are excluded from rate calculations.

The accepted interval is 2 minutes through 2 hours. This same bound admits delayed observations at 5, 20 and 60 minute sampling. Recorded span is first-to-last elapsed time in the view. Observed coverage sums acceptable chronological bracket durations. Charging coverage counts brackets with both endpoints connected. Eligible discharge excludes any connection, charge edge or suspected recharge flag and larger unexplained gains. Uncovered time and observed but ineligible time contribute no predicted discharge. Small upward readings can offset downward readings through signed net aggregation. Intervals are clipped to each window. A partial overlap contributes a proportional share of the measured change for aggregates. History only displays real sample values.

**Drain** uses a rolling 24-hour window. With partial coverage, **Observed drain** shows net battery loss in percentage points across eligible intervals. The coverage bar is eligible seconds divided by 86,400. For example, 12h 26m of eligible time fills about 52% of the bar. This is observed coverage, independent of forecast confidence. If there is not enough evidence to show an observed loss, the screen says **Collecting** and shows eligible time when available. **24h drain** is shown for full eligible coverage.

A comparable 24-hour rate needs at least 12 eligible hours, 0.5 points of net loss, and a rate above 0.02 points per hour. Acceleration compares that rate against the preceding 24-hour window when its rate is supported and exceeds 0.05 points per hour. Drain displays the prior rate comparison when coverage is complete and the comparison is available. The six four-hour buckets still contribute to recent shift detection in the forecast.

**BY TIME** splits the rolling 24-hour window into configured local day and night periods. Both rates are in percentage points per hour. Day needs at least six eligible hours and 0.3 points of net loss. Night needs at least four eligible hours and 0.2 points of net loss. Both require a rate above 0.02 points per hour. An unsupported rate shows **N/A**, and the screen compares Night against Day only when both qualify. The configured night period does not measure sleep.

## Adaptive forecast and precision

Four disjoint evidence bands cover ages 0–6h, 6–24h, 24–72h and 72h–15d within the tracked cycle. Nested streaming sums provide the bands without retaining decoded history. Each band needs at least 35% coverage and a minimum duration of 4h, 6h, 12h or 24h respectively. Their base weights are 0.32, 0.34, 0.23 and 0.11, each scaled by its actual coverage and normalized across eligible bands. Signed rates are combined before applying the final positive-rate minimum.

Where a positive comparison baseline exists, the six-hour rate has bounded influence. Both of the latest four-hour bins must support the same shift before the recent band receives more weight. A sustained shift can lower confidence. Very small or zero net loss does not produce an infinite prediction.

- **Learning** requires more evidence. A provisional estimate needs at least 6h of valid intervals, at least four valid intervals, 0.5 points of retained net loss, a supported recent band or history blend, at least 4h of valid last-day coverage, and at least 35% retained coverage.
- **Provisional** shows a rounded approximate estimate. It may coexist with a Drain screen that lacks adequate 24-hour coverage.
- **Limited** requires at least 24 covered hours, 1 point of retained net loss and 50% retained coverage. **Good** requires at least 72 covered hours, 3 points of loss, 65% coverage, three covered full UTC days, consistent daily rates and no sustained recent shift.

The estimated daily rate is hourly rate × 24. Remaining, full-charge and target runtime divide live percentage, 100 and the positive distance to the configured target respectively by this daily rate. At or below target the delay is zero. Garmin ETA is separate and supplied by the device. Good-quality empirically variable forecasts can show an ordered band using 1.5 median absolute deviations in daily-equivalent rates. This is a description of historical variability, not a statistical confidence interval. Rounded days and an approximate charge date communicate limited precision.

## Activity, insights and cache

The activity callback provides sport and subsport but has no verified start time, duration or GPS status. The app shows a completion marker and, if valid samples bracket it, nearby signed battery change. Workout-specific consumption, exact excess and workout-free scenarios require boundaries the app cannot establish. The app never activates sensors to infer them.

One foreground insight can surface a nearby recharge, a large comparable 24-hour drain increase, a corroborated recent shift, an observed change near a completion marker, or a nighttime rate change. Changes in the data are described without claiming their cause.

The summary version, cache generation, known cycle, latest observation and settings revision must match. Summaries expire after two hours and store the daily estimate and confidence. Overview and glance rebase the cached rate on current battery. Overview can use a provisional result after Forecast computes it. Glance requires the established Limited or Good stage before using a personalized estimate. No full analytics run occurs in glance or background.

Synthetic rolling-origin tests compare against the Phase 8 predictor using later observations held out of each calculation. A forecast-scoring prototype is exercised in tests and excluded from this candidate to retain foreground memory headroom.
