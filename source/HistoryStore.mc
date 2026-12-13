import Toybox.Application.Storage;
import Toybox.Lang;
import Toybox.Time;

(:background)
module HistoryStore {
    const SLOTS = 17;
    const LIMIT = 128;
    const RETAIN = 1296000;
    const META = "meta1";
    // UI startup must never decode history. Recovery remains with the writer.
    function quickMetadata() {
        var m = Storage.getValue(META);
        if (!(m instanceof Dictionary) || m["v"] != 1) {
            m = {"v"=>1, "rev"=>0, "last"=>0, "level"=>-1, "flags"=>0,
                "cycle"=>0, "start"=>-1, "connected"=>0, "sessionLevel"=>-1,
                "probable"=>0, "bg"=>0, "bgLast"=>0, "lastInbox"=>0};
        }
        if (!(m["rev"] instanceof Number) || !(m["last"] instanceof Number) ||
            !(m["level"] instanceof Number) || !(m["flags"] instanceof Number) ||
            !(m["cycle"] instanceof Number) || !(m["start"] instanceof Number) ||
            !(m["connected"] instanceof Number) || !(m["sessionLevel"] instanceof Number)) {
            m = {"v"=>1, "rev"=>0, "last"=>0, "level"=>-1, "flags"=>0,
                "cycle"=>0, "start"=>-1, "connected"=>0, "sessionLevel"=>-1,
                "probable"=>0, "bg"=>0, "bgLast"=>0, "lastInbox"=>0};
        }
        if (!(m["bg"] instanceof Number)) { m["bg"] = 0; }
        if (!(m["bgLast"] instanceof Number)) { m["bgLast"] = 0; }
        if (!(m["lastInbox"] instanceof Number)) { m["lastInbox"] = 0; }
        if (!(m["track"] instanceof Number) || m["track"] < 0) { m["track"] = 0; }
        if (!(m["session"] instanceof Number) || m["session"] < 0) { m["session"] = 0; }
        return m;
    }
    function metadata() {
        var m = quickMetadata();
        var now = Time.now().value();
        // A chunk may have committed before metadata in an interrupted append.
        for (var offset = 0; offset <= 1; offset += 1) {
            var day = ((now / 86400).toNumber()) - offset;
            var data = chunkBytes(((day % SLOTS) + SLOTS) % SLOTS, day);
            for (var j = 0; j < data.size(); j += 7) {
                var t = SampleCodec.time(data,j);
                if (t > m["last"] && t <= now+300 && t >= now-RETAIN) {
                    m["last"] = t;
                    m["level"] = SampleCodec.level(data,j);
                    m["flags"] = data[j+6];
                    m["rev"] = m["rev"] + 1;
                    m["recovered"] = 1;
                }
            }
        }
        return m;
    }
    function slot(t) { return ((t / 86400) % SLOTS).toNumber(); }
    function key(i) { return "h" + i; }
    // Legacy dictionaries and the newer bare packed day share the same key.
    // The record timestamp identifies the day without a stored wrapper.
    function bytes(value, day) {
        if (value instanceof ByteArray) { return value; }
        if (value instanceof Dictionary && value["v"] == 1 && value["day"] == day &&
            value["data"] instanceof ByteArray) { return value["data"]; }
        return null;
    }
    function chunkBytes(i, day) {
        var data = bytes(Storage.getValue(key(i)), day);
        if (data == null) { return new [0]b; }
        var allValid = data.size() % 7 == 0 && data.size() <= LIMIT*7;
        if (allValid) {
            for (var n = 0; n < data.size(); n += 7) {
                if (!SampleCodec.good(data,n) || (SampleCodec.time(data,n)/86400).toNumber() != day) {
                    allValid = false; break;
                }
            }
        }
        if (allValid) { return data; }
        var clean = new [0]b;
        for (var k = 0; k + 7 <= data.size() && k < LIMIT * 7; k += 7) {
            if (SampleCodec.good(data,k) && (SampleCodec.time(data,k) / 86400).toNumber() == day) {
                clean.addAll(data.slice(k,k+7));
            }
        }
        return clean;
    }
    function append(t, level, flags, m) {
        if (!SampleCodec.valid(t, level, flags)) { return false; }
        var day = (t / 86400).toNumber();
        var i = slot(t);
        var newDay = m["last"]/86400 != day;
        var data = chunkBytes(i, day);
        var n = data.size();
        if (n >= 7) {
            var prior = SampleCodec.time(data, n-7);
            if (t <= prior && (flags & 4) == 0) { return false; }
            if (t - prior < 120 && ((flags & 4) == 0) && ((data[n-1] & 4) == 0)) { return false; }
        }
        if (n >= LIMIT * 7) {
            // Preserve both edges and event samples, thinning ordinary samples.
            var thin = new [0]b;
            for (var j = 0; j < n; j += 7) {
                if (j == 0 || j >= n-7 || (data[j+6] & 4) != 0 || ((j / 7) % 2) == 0) {
                    thin.addAll(data.slice(j,j+7));
                }
            }
            if (thin.size() >= LIMIT * 7) { thin = thin.slice(7,thin.size()); }
            data = thin;
        }
        SampleCodec.put(data,t,level,flags);
        Storage.setValue(key(i), data);
        m["last"] = t;
        m["level"] = level;
        m["flags"] = flags;
        m["rev"] = m["rev"] + 1;
        m["recovered"] = 0;
        Storage.setValue(META,m);
        // The rolling cutoff intersects one UTC day. Process it without
        // retaining the current day's bytes alongside the oldest day.
        data = null;
        pruneDay(t,newDay);
        pruneEvents(t);
        return true;
    }
    function pruneDay(now,newDay) {
        var cutoff = now-RETAIN;
        var day = (cutoff/86400).toNumber();
        if (newDay) {
            // A clock rollback can leave a different day in this position.
            var expired = day-1;
            var expiredKey = key(expired%SLOTS);
            var old = bytes(Storage.getValue(expiredKey),expired);
            if (old != null && old.size()>=7 && SampleCodec.good(old,0) &&
                (SampleCodec.time(old,0)/86400).toNumber()==expired) {
                Storage.deleteValue(expiredKey);
            }
        }
        var cutoffKey = key(day%SLOTS);
        var edge = bytes(Storage.getValue(cutoffKey),day);
        if (edge==null || edge.size()<7 || edge.size()>LIMIT*7) { return; }
        if (SampleCodec.good(edge,0) && SampleCodec.time(edge,0)>=cutoff &&
            (SampleCodec.time(edge,0)/86400).toNumber()==day) { return; }
        var keep = new [0]b;
        for (var p=0; p+7<=edge.size(); p+=7) {
            if (SampleCodec.good(edge,p)) {
                var t=SampleCodec.time(edge,p);
                if (t>=cutoff && (t/86400).toNumber()==day) {
                    SampleCodec.put(keep,t,SampleCodec.level(edge,p),edge[p+6]);
                }
            }
        }
        if (keep.size()==0) {
            // An unrelated ring occupant may be valid after a clock change.
            if ((SampleCodec.time(edge,0)/86400).toNumber()==day) { Storage.deleteValue(cutoffKey); }
        } else if (keep.size()!=edge.size()) { Storage.setValue(cutoffKey,keep); }
    }
    function pruneEvents(now) {
        var events = Storage.getValue("events1");
        if (!(events instanceof Array)) { return; }
        var kept = [];
        var first = events.size() > 32 ? events.size()-32 : 0;
        for (var i = first; i < events.size(); i += 1) {
            var e = events[i];
            if (e instanceof Array && e.size() == 3 && e[0] instanceof Number &&
                e[0] >= now-RETAIN && e[0] <= now+300) { kept.add(e); }
        }
        if (kept.size() != events.size()) { Storage.setValue("events1",kept); }
    }
    (:testSupport)
    function chunk(i, day) { return {"data"=>chunkBytes(i,day)}; }
    (:testSupport)
    function count(now) {
        var total=0;
        var first=((now-RETAIN)/86400).toNumber();
        var last=((now+300)/86400).toNumber();
        for (var day=first; day<=last; day+=1) {
            var data=chunkBytes(day%SLOTS,day);
            for (var p=0; p<data.size(); p+=7) {
                var t=SampleCodec.time(data,p);
                if (t>=now-RETAIN && t<=now+300) { total+=1; }
            }
        }
        return total;
    }
    function clear() {
        for (var i = 0; i < SLOTS; i += 1) { Storage.deleteValue(key(i)); }
        Storage.deleteValue("events1");
    }
}
