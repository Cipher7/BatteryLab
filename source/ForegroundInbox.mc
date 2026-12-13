import Toybox.Application.Storage;
import Toybox.Lang;

(:background)
module ForegroundInbox {
    const LIMIT = 32;
    function key(i) { return "f" + i; }
    function append(t, level, connected) {
        var flags = (connected ? 1 : 0) | 2;
        if (!SampleCodec.valid(t,level,flags)) { return false; }
        var day = (t / 86400).toNumber();
        var slot = HistoryStore.slot(t);
        var c = Storage.getValue(key(slot));
        if (!(c instanceof Dictionary) || c["v"] != 1 || c["day"] != day ||
            !(c["data"] instanceof ByteArray)) { c = {"v"=>1,"day"=>day,"data"=>new [0]b}; }
        var data = c["data"];
        var n = data.size();
        if (n % 7 != 0 || n > LIMIT*7) { data = new [0]b; n = 0; }
        if (n >= 7) {
            var previous = SampleCodec.time(data,n-7);
            if (t <= previous) { return false; }
            if (t - previous < 120 && SampleCodec.level(data,n-7) == level &&
                (data[n-1] & 1) == (flags & 1)) { return false; }
        }
        if (n >= LIMIT*7) { data = data.slice(7,n); }
        SampleCodec.put(data,t,level,flags);
        c["data"] = data;
        Storage.setValue(key(slot),c);
        return true;
    }
    function drain(now) {
        var m = HistoryStore.metadata();
        var floor = m["lastInbox"];
        var processed = 0;
        var today = (now / 86400).toNumber();
        for (var day = today-1; day <= today; day += 1) {
            var slot = ((day % HistoryStore.SLOTS) + HistoryStore.SLOTS) % HistoryStore.SLOTS;
            var c = Storage.getValue(key(slot));
            if (!(c instanceof Dictionary) || c["v"] != 1 || c["day"] != day ||
                !(c["data"] instanceof ByteArray)) { continue; }
            var data = c["data"];
            for (var i = 0; i + 7 <= data.size() && i < LIMIT*7; i += 7) {
                if (!SampleCodec.good(data,i)) { continue; }
                var t = SampleCodec.time(data,i);
                if (t > floor && t <= now+300 && t >= now-HistoryStore.RETAIN) {
                    if (t > m["last"]) {
                        CoreEngine.process(t,SampleCodec.level(data,i),(data[i+6] & 1) != 0,4);
                    }
                    floor = t;
                    m = HistoryStore.metadata();
                    m["lastInbox"] = floor;
                    Storage.setValue(HistoryStore.META,m);
                    processed += 1;
                    if (processed >= 8) { return; }
                }
            }
        }
    }
    (:testSupport)
    function pending(after, now) {
        var total = 0;
        var today = (now / 86400).toNumber();
        for (var day = today-1; day <= today; day += 1) {
            var slot = ((day % HistoryStore.SLOTS) + HistoryStore.SLOTS) % HistoryStore.SLOTS;
            var c = Storage.getValue(key(slot));
            if (c instanceof Dictionary && c["v"] == 1 && c["day"] == day &&
                c["data"] instanceof ByteArray) {
                var data = c["data"];
                for (var i = 0; i + 7 <= data.size() && i < LIMIT*7; i += 7) {
                    if (SampleCodec.good(data,i) && SampleCodec.time(data,i) > after &&
                        SampleCodec.time(data,i) <= now+300) { total += 1; }
                }
            }
        }
        return total;
    }
    (:testSupport)
    function clear() {
        for (var i=0; i<HistoryStore.SLOTS; i+=1) { Storage.deleteValue(key(i)); }
    }
}
