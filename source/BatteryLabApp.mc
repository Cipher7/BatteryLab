import Toybox.Application;
import Toybox.WatchUi;

(:background, :glance)
class BatteryLabApp extends Application.AppBase {
    function initialize() { AppBase.initialize(); }
    function getInitialView() {
        CoreEngine.observe(1);
        CoreEngine.schedule();
        CoreEngine.syncActivityRegistration();
        var v=new MainView();
        return [v,new MainInput(v)];
    }
    function getGlanceView() { return [new BatteryGlance()]; }
    function getServiceDelegate() { return [new BatteryService()]; }
}
