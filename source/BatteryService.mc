import Toybox.Background;
import Toybox.System;

(:background)
class BatteryService extends System.ServiceDelegate {
    function initialize() { ServiceDelegate.initialize(); }
    function onTemporalEvent() {
        try { CoreEngine.observe(2); } catch (e) { }
        Background.exit(null);
    }
    function onActivityCompleted(activity) {
        try { CoreEngine.activityCompleted(activity); } catch (e) { }
        Background.exit(null);
    }
}
