# Instinct 2 interface

BatteryLab uses a black background and white foreground on its custom pages, details, and settings. The 176 × 176 display and its upper-right 62 × 62 circle have separate drawing regions. The layout measures native text before drawing. Battery, Drain, and Forecast use a complete native hero string, with 31 px native line height. Supporting values use 24 px native text, and labels and the readable fallback use 23 px. The full widget has no theme toggle. Garmin controls native menu and glance selection colors.

## Controls

Press **GPS** from the glance to open the widget. **UP/DOWN** cycle Battery, History, Drain, and Forecast. **GPS** opens the page detail and **BACK** returns. **MENU** opens BatteryLab settings. **LIGHT** remains a system key.

| Page | Main display | GPS detail |
| --- | --- | --- |
| **Battery** | Live percentage in the circle. The estimate’s status sits below the header. The personalized view shows runtime, Drain, Plugged, and Today. Learning can display a labeled Garmin estimate. Charging shows observed session gain or connection status. | Insight, including Learning while the comparison evidence is insufficient. |
| **History** | Solid traces over dotted guides. Unobserved gaps stay blank. The signed **Net** footer is the last stored level minus the first and includes charging gains. The circle shows the preset or fitted observation span. | Inspector. **UP/DOWN** selects representative stored readings. **GPS** cycles 24h, 3d, 7d, and 15d. The cursor and plot share the same scale. |
| **Drain** | **Observed drain** and eligible time for partial data. The bar shows eligible time divided by 24 hours. **Collecting** appears when evidence is insufficient. Full coverage can show **24h drain** and a supported prior rate comparison. | **BY TIME**, with **Day** and **Night** in percentage points per hour. An unavailable rate shows **N/A**. Press **GPS** again for Activity. |
| **Forecast** | Estimated runtime or range, time to the configured target, and Garmin’s estimate where available. The **LOW** badge and **Low confidence** caption describe provisional or limited evidence. | Charge detail, including the estimated charge date, configured target, and full-charge runtime when supported. |

History fits the horizontal scale when the observed span occupies less than half the requested window. Fitting changes the plotted span while the inspector still cycles the requested windows. Activity ticks identify completion callbacks. The Activity detail shows their recorded time and nearby observed battery change when supported. Exact workout duration, GPS use, and power attribution are unavailable.

## Settings and glance

**MENU** includes sampling, activity markers, recharge gain threshold, charge target, local night start and end, **Erase**, **About**, and **Data**. Use **UP/DOWN** to navigate or change the selected setting and **GPS** to select or return to the list. The 5-minute mode requires confirmation and expires after two hours. **Erase** requires confirmation and queues a history reset for the next background callback.

**Data** shows **Last** for the latest saved observation, **BG** for the last saved temporal observation, **Saved** for the count of saved temporal observations, and **Age** for the known cycle age. The selected interval appears in the circle.

The glance has two measured rows. It shows live battery and uses the cached personalized estimate when confidence is Limited or Good, otherwise it labels Garmin’s estimate when available. Charging has a separate glance state. The glance does not scan history.
