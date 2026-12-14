# Changelog

## v0.1

First production build of BatteryLab, an offline battery tracking widget for Garmin Instinct 2 Solar.

- **Battery and glance.** See the live battery percentage and estimated runtime at a glance. The full widget distinguishes Learning, a personalized estimate, and Charging. Battery and Forecast use native typography with the estimate and its units on one line. The widget, details, and settings use a dark theme.
- **History.** Explore up to 15 days of stored observations, or the current cycle if it is shorter. The chart adapts its scale to the readings, leaves unsupported gaps blank, and marks charging and activity completions. The inspector lets you move between recorded readings and switch between 24-hour, 3-day, 7-day, and 15-day views.
- **Drain and BY TIME.** See observed battery loss and how much of the rolling 24-hour window supports it. Partial coverage has its own indicator, and complete coverage can show a comparison against the prior drain rate. The BY TIME detail shows separate Day and Night rates and opens Activity for the latest recorded completion and nearby battery change when available.
- **Forecast and insights.** Get an adaptive remaining-runtime estimate or range when the observations support one. Forecast shows the time to your charge target, labels low confidence, and lists Garmin’s estimate separately when available. Details include an estimated charge date and full-charge runtime where supported. Insights surface supported changes in drain and charging.
- **Charging.** Plugged shows the approximate age of the last observed connection. Today shows supported external charging gains in percentage points for the current local day. A qualifying recharge starts a fresh discharge cycle while keeping the plug-in age and supported daily gain. Smaller top-ups preserve the current cycle.
- **Sampling and settings.** Choose 20-minute balanced sampling, 60-minute saver sampling, or a confirmed 5-minute diagnostic mode that expires after two hours. Set night hours, the charge target, the gain needed to start a fresh cycle, and whether to record activity markers. MENU → Data shows saved observation status and the cycle age when known. Erasing history requires confirmation.
- **Storage and responsiveness.** Battery and glance open from live readings and a small cached summary. History loads only when needed and uses bounded storage, with support for older stored readings.
- **Privacy.** Observations stay on the watch. BatteryLab uses existing system statistics without network access, telemetry, or additional sensor activation.
