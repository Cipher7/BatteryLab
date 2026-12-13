import Toybox.Application.Storage;
import Toybox.Lang;

(:glance)
module SummaryStore {
    const KEY = "summary1";
    function token(meta,settingsRevision) {
        return meta["rev"]+":"+settingsRevision+":"+meta["cycle"]+":"+meta["last"];
    }
    // Version 3 stores the inferred daily rate. Reapply it to live battery
    // instead of reusing an ETA computed at an older battery level.
    function read(revision, now) {
        var s=Storage.getValue(KEY);
        if (!(s instanceof Dictionary) || s["v"]!=3 ||
            !(s["rev"] instanceof String) || !s["rev"].equals(revision) ||
            !(s["at"] instanceof Number) || s["at"]>now || now-s["at"]>7200 ||
            !(s["dataAt"] instanceof Number) || s["dataAt"]>now || now-s["dataAt"]>7200) { return null; }
        return s;
    }
    function eta(s,battery) {
        if (s==null || battery==null || !(s["daily"] instanceof Float) || s["daily"]<=0.48) { return null; }
        return battery/s["daily"];
    }
    function writeModel(revision,now,model) {
        Storage.setValue(KEY,{"v"=>3,"rev"=>revision,"at"=>now,"dataAt"=>model["dataAt"],
            "daily"=>model["dailyDrain"],"confidence"=>model["confidence"]});
    }
}
