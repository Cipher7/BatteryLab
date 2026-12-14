import Toybox.Application.Storage;
import Toybox.Background;
import Toybox.System;
import Toybox.Time;
import Toybox.Lang;

(:background)
module CoreEngine {
    // Flags: 1 observed external power, 2 foreground, 4 charge/event edge, 8 suspected recharge.
    function observe(source) {
        var now = Time.now().value();
        if (Config.reconcile(now)) { schedule(); }
        var stats = System.getSystemStats();
        if (stats == null || stats.battery == null || stats.battery < 0 || stats.battery > 100) { return false; }
        var level = (stats.battery * 100 + 0.5).toNumber();
        var connected = stats.charging == true;
        if (source == 1) { return ForegroundInbox.append(now,level,connected); }
        applyResetRequest(now);
        ForegroundInbox.drain(now);
        return process(now, level, connected, source);
    }
    // The foreground owns the request key; only this service changes canonical history.
    function applyResetRequest(now) {
        var request = Storage.getValue("reset1");
        if (request == null) { return false; }
        if (!(request instanceof Dictionary) || request["v"] != 1 ||
            !SampleCodec.valid(request["at"],request["level"],0)) {
            Storage.deleteValue("reset1");
            return false;
        }
        var resetAt = request["at"] > now+300 ? now : request["at"];
        HistoryStore.clear();
        var m = HistoryStore.metadata();
        m["rev"] += 1;
        m["last"] = 0; m["level"] = -1; m["flags"] = 0;
        m["track"] = resetAt; m["cycle"] = resetAt;
        m["start"] = request["level"];
        m["lastInbox"] = resetAt;
        m["probable"] = 0;
        Storage.setValue(HistoryStore.META,m);
        Storage.deleteValue("reset1");
        return true;
    }
    // Injected observations make charge and storage behavior deterministic in SDK tests.
    function process(now, level, connected, source) {
        if (!SampleCodec.valid(now, level, 0)) { return false; }
        var m = HistoryStore.metadata();
        var wasConnected=m["connected"]==1;
        // Never let a duplicate or a slightly late observation create a new power edge.
        if (m["last"]>0 && now<=m["last"] && now>=m["last"]-300) { return false; }
        var flags = (connected ? 1 : 0) | ((source == 1 || source == 4) ? 2 : 0);
        if (m["last"] > 0 && now - m["last"] > HistoryStore.RETAIN + 86400) {
            HistoryStore.clear();
            m["track"] = now;
            m["start"] = level;
        }
        if (m["last"] == 0) {
            m["track"] = now;
            m["start"] = level;
        } else if (now < m["last"] - 300) {
            // Clock rollback: retain old observations, begin a new safe segment.
            m["track"] = now;
            flags |= 4;
        }
        if (connected && m["connected"] != 1) {
            m["connected"] = 1;
            m["session"] = now;
            m["sessionLevel"] = level;
            flags |= 4;
        } else if (!connected && m["connected"] == 1) {
            m["connected"] = 0;
            flags |= 4;
            if (ChargeLogic.meaningful(m["sessionLevel"], level, Config.read()["charge"])) {
                HistoryStore.clear();
                m["cycle"] = now;
                m["start"] = level;
                m["track"] = now;
                m["rev"] = m["rev"] + 1;
            }
            m["sessionLevel"] = -1;
        }
        if (!connected && m["last"] > 0 && m["connected"] == 0 &&
            ChargeLogic.probable(m["level"], level, now - m["last"])) {
            // Could be solar or a missed connection. Mark uncertainty; never reset on this alone.
            m["probable"] = now;
            flags |= 8;
        }
        if (m["last"] > 0 && now >= m["last"] && now - m["last"] < 120 &&
            (flags & 4) == 0 && level == m["level"]) {
            if (m["recovered"] == 1) {
                m["recovered"] = 0;
                Storage.setValue(HistoryStore.META,m);
            }
            return false;
        }
        if (source == 2) {
            m["bg"] = m["bg"] + 1;
            m["bgLast"] = now;
        }
        ChargeLogic.record(m,now,level,connected,wasConnected);
        return HistoryStore.append(now, level, flags, m);
    }
    (:testSupport)
    function state(m) {
        if (m["connected"] == 1) { return "CONNECTED"; }
        if (m["last"] == 0 || !(m["track"] instanceof Number) ||
            m["last"] - m["track"] < 21600 || m["start"] - m["level"] < 100) { return "LEARNING"; }
        return "NORMAL";
    }
    function schedule() {
        var minutes = Config.interval(Time.now().value());
        var prior = Background.getTemporalEventRegisteredTime();
        if (prior instanceof Time.Duration && prior.value() == minutes * 60) { return; }
        Background.registerForTemporalEvent(new Time.Duration(minutes * 60));
    }
    function syncActivityRegistration() {
        var enabled = Config.read()["activity"];
        var registered = Background.getActivityCompletedEventRegistered();
        if (enabled && !registered) { Background.registerForActivityCompletedEvent(); }
        if (!enabled && registered) { Background.deleteActivityCompletedEvent(); }
    }
    function activityCompleted(activity) {
        if (!Config.read()["activity"]) { return; }
        var now = Time.now().value();
        var sport = activity != null && activity.hasKey(:sport) ? activity[:sport] : -1;
        var subSport = activity != null && activity.hasKey(:subSport) ? activity[:subSport] : -1;
        if (ActivityEvents.record(now,sport,subSport)) { observe(3); }
    }
}
