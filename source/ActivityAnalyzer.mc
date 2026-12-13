import Toybox.Application.Storage;
import Toybox.Lang;

// Completion markers do not contain activity start, end, duration, or GPS status.
module ActivityAnalyzer {
    function latest(now) {
        var events = Storage.getValue("events1");
        if (!(events instanceof Array)) { return null; }
        var best = null;
        var first = events.size() > 32 ? events.size()-32 : 0;
        for (var i = first; i < events.size(); i += 1) {
            var e = events[i];
            if (e instanceof Array && e.size() == 3 && e[0] instanceof Number &&
                e[0] >= now-HistoryStore.RETAIN && e[0] <= now+300 &&
                (best == null || e[0] > best["at"])) {
                best = {"at"=>e[0],"sport"=>e[1],"subSport"=>e[2],
                    "nearbyDrop"=>null,"nearbyHours"=>null,"observedOnly"=>true};
            }
        }
        return best;
    }
    // Reserved for future verified start/end observations. Never called for completion-only events.
    (:testSupport)
    function boundedEstimate(startTime,endTime,beforeTime,afterTime,beforeLevel,afterLevel,normalRate,flags) {
        if (startTime == null || endTime == null || beforeTime == null || afterTime == null ||
            normalRate == null || endTime <= startTime || beforeTime > startTime || afterTime < endTime ||
            afterTime-beforeTime > 7200 || (flags & 13) != 0) { return null; }
        var hours = (afterTime-beforeTime) / 3600.0;
        var drop = (beforeLevel-afterLevel) / 100.0;
        if (hours <= 0 || drop < 0) { return null; }
        var excess = drop-normalRate*hours;
        if (excess < 0) { excess = 0.0; }
        return {"nearbyDrop"=>drop,"nearbyHours"=>hours,"excess"=>excess,
            "source"=>"verified-bounds","uncertain"=>true};
    }
}
