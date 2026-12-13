import Toybox.Application.Storage;
import Toybox.Background;
import Toybox.Time;
import Toybox.Lang;

(:background)
module Config {
    const KEY = "cfg1";
    function read() {
        var c = Storage.getValue(KEY);
        if (!(c instanceof Dictionary) || c["v"] != 1) {
            return {"v"=>1, "rev"=>0, "mode"=>20, "restore"=>20, "expiry"=>0, "charge"=>5, "target"=>20, "activity"=>true, "nightStart"=>23, "nightEnd"=>7};
        }
        if (!(c["rev"] instanceof Number) || c["rev"] < 0) { c["rev"] = 0; }
        if (c["mode"] != 20 && c["mode"] != 60 && c["mode"] != 5) { c["mode"] = 20; }
        if (c["restore"] != 20 && c["restore"] != 60) { c["restore"] = 20; }
        if (c["charge"] != 3 && c["charge"] != 5 && c["charge"] != 10) { c["charge"] = 5; }
        if (c["target"] != 10 && c["target"] != 20 && c["target"] != 30) { c["target"] = 20; }
        if (!(c["expiry"] instanceof Number)) { c["expiry"] = 0; }
        if (!(c["activity"] instanceof Boolean)) { c["activity"] = true; }
        if (!(c["nightStart"] instanceof Number) || c["nightStart"] < 0 || c["nightStart"] > 23) { c["nightStart"] = 23; }
        if (!(c["nightEnd"] instanceof Number) || c["nightEnd"] < 0 || c["nightEnd"] > 23) { c["nightEnd"] = 7; }
        if (c["nightStart"] == c["nightEnd"]) { c["nightStart"] = 23; c["nightEnd"] = 7; }
        return c;
    }
    function interval(now) {
        var c = read();
        if (c["mode"] == 5 && now >= c["expiry"]) { return c["restore"]; }
        return c["mode"];
    }
    function reconcile(now) {
        var c = read();
        if (c["mode"] == 5 && now >= c["expiry"]) {
            return true;
        }
        return false;
    }
    function setMode(mode, now) {
        if (mode != 5 && mode != 20 && mode != 60) { return false; }
        var c = read();
        if (mode != 5 && c["mode"] == mode && c["expiry"] == 0) { return true; }
        var oldInterval = interval(now);
        if (mode == 5) {
            if (c["mode"] != 5) { c["restore"] = c["mode"]; }
            c["expiry"] = now + 7200;
        } else { c["expiry"] = 0; }
        c["mode"] = mode;
        c["rev"] += 1;
        Storage.setValue(KEY, c);
        if (interval(now) != oldInterval) { CoreEngine.schedule(); }
        return true;
    }
    function setActivity(enabled) {
        if (!(enabled instanceof Boolean)) { return false; }
        var c = read();
        if (c["activity"] == enabled) { return true; }
        c["activity"] = enabled;
        c["rev"] += 1;
        Storage.setValue(KEY,c);
        CoreEngine.syncActivityRegistration();
        return true;
    }
    function setTarget(target) {
        if (target != 10 && target != 20 && target != 30) { return false; }
        var c = read();
        if (c["target"] != target) { c["target"] = target; c["rev"] += 1; Storage.setValue(KEY,c); }
        return true;
    }
    function setCharge(threshold) {
        if (threshold != 3 && threshold != 5 && threshold != 10) { return false; }
        var c = read();
        if (c["charge"] != threshold) { c["charge"] = threshold; c["rev"] += 1; Storage.setValue(KEY,c); }
        return true;
    }
    function setNight(startHour,endHour) {
        if (!(startHour instanceof Number) || !(endHour instanceof Number) ||
            startHour < 0 || startHour > 23 || endHour < 0 || endHour > 23 ||
            startHour == endHour) { return false; }
        var c = read();
        if (c["nightStart"] != startHour || c["nightEnd"] != endHour) {
            c["nightStart"] = startHour; c["nightEnd"] = endHour;
            c["rev"] += 1; Storage.setValue(KEY,c);
        }
        return true;
    }
}
