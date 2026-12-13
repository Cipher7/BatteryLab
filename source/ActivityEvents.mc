import Toybox.Application.Storage;
import Toybox.Lang;

(:background)
module ActivityEvents {
    function record(now,sport,subSport) {
        if (!(now instanceof Number) || now < 946684800 || now > 2147483647) { return false; }
        if (!(sport instanceof Number)) { sport = -1; }
        if (!(subSport instanceof Number)) { subSport = -1; }
        var events = Storage.getValue("events1");
        if (!(events instanceof Array)) { events = []; }
        var fresh = [];
        var first = events.size() > 32 ? events.size()-32 : 0;
        for (var i = first; i < events.size(); i += 1) {
            var e = events[i];
            if (e instanceof Array && e.size() == 3 && e[0] instanceof Number &&
                e[0] >= now-HistoryStore.RETAIN && e[0] <= now+300) { fresh.add(e); }
        }
        if (fresh.size() > 0) {
            var last = fresh[fresh.size()-1];
            if (now >= last[0] && now-last[0] < 60 && sport == last[1] && subSport == last[2]) {
                return false;
            }
        }
        if (fresh.size() >= 32) { fresh = fresh.slice(1,32); }
        fresh.add([now,sport,subSport]);
        Storage.setValue("events1",fresh);
        return true;
    }
}
