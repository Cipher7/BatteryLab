# BatteryLab privacy notice

BatteryLab reads battery level and external power status from the watch. If activity markers are enabled, it records the time of an activity completion callback and its activity type when available. BatteryLab does not request location, activate sensors, or read workout routes or heart-rate records.

Battery readings, activity markers, settings, and cached estimates stay in BatteryLab's local storage on the watch. Raw history is bounded to 15 days or the current tracking segment. Some settings and summarized charging or cycle information can persist beyond that window. BatteryLab does not transmit this information to the developer or any third party. It does not require an account, include analytics or advertising services, or use a network connection.

You can turn off new activity markers in **MENU → Activity**. To clear recorded history and activity markers, confirm **MENU → Erase**. The reset runs on a background callback. Erase is a history reset. Settings and some charging metadata are stored separately.

BatteryLab uses the Connect IQ **Background** permission to sample watch battery information while the widget is closed and to receive activity completion callbacks if enabled.

For privacy or support questions about BatteryLab, contact the developer through the app's Connect IQ Store listing when available. If you choose to send a diagnostic log, review it for personal information before sharing it.
