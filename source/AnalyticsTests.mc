import Toybox.System;
import Toybox.Test;
import Toybox.Time;
import Toybox.Lang;
import Toybox.Time.Gregorian;
import Toybox.Background;
import Toybox.Application.Storage;

(:test)
function steadyRuntimeFixture(logger as Test.Logger) as Boolean {
    var now = 1800000000;
    var cfg = Config.read();
    var a = new AnalyticsAccumulator(now,now-86400,cfg,null);
    for (var h = 0; h <= 24; h += 1) { a.add(now-86400+h*3600,8000-h*25,0); }
    var m = AnalyticsEngine.summarize(a,74.0,null,20);
    Test.assertEqual(m["validIntervals"],24);
    Test.assert(m["rate24"] > 0.249 && m["rate24"] < 0.251);
    Test.assert(m["dailyDrain"] > 5.99 && m["dailyDrain"] < 6.01);
    Test.assert(m["etaDays"] > 12.32 && m["etaDays"] < 12.34);
    Test.assert(m["fullDays"] > 16.66 && m["fullDays"] < 16.68);
    Test.assert(m["thresholdDays"] > 8.99 && m["thresholdDays"] < 9.01);
    Test.assertEqual(m["confidence"],"Limited");
    Test.assert(m["rangeLowDays"] == null);
    return true;
}

(:test)
function flatJitterAndGapFixture(logger as Test.Logger) as Boolean {
    var now = 1800000000;
    var cfg = Config.read();
    var flat = new AnalyticsAccumulator(now,now-21600,cfg,null);
    var values = [8000,8020,7990,8010,8000,7995,8000];
    for (var i = 0; i < values.size(); i += 1) { flat.add(now-21600+i*3600,values[i],0); }
    var f = AnalyticsEngine.summarize(flat,80.0,null,20);
    Test.assert(f["rate"] == null && f["etaDays"] == null);
    Test.assertEqual(f["confidence"],"Learning");
    var gap = new AnalyticsAccumulator(now,now-18000,cfg,null);
    gap.add(now-18000,8000,0);
    gap.add(now-3600,7800,0); // Four-hour gap is not covered.
    gap.add(now,7750,0);
    var g = AnalyticsEngine.summarize(gap,77.5,null,20);
    Test.assertEqual(g["validIntervals"],1);
    Test.assertEqual(g["rejectedIntervals"],1);
    Test.assert(g["rate"] == null && g["recentCoverage"] < 0.1);
    return true;
}

(:test)
function chargingExclusionFixture(logger as Test.Logger) as Boolean {
    var now = 1800003600;
    var a = new AnalyticsAccumulator(now,now-18000,Config.read(),null);
    a.add(now-18000,8000,0);
    a.add(now-14400,8500,5);
    a.add(now-10800,8500,1);
    a.add(now-7200,8400,4);
    a.add(now-3600,8300,0);
    a.add(now,8200,0);
    var m = AnalyticsEngine.summarize(a,82.0,null,20);
    Test.assertEqual(m["validIntervals"],1);
    Test.assertEqual(m["rejectedIntervals"],4);
    Test.assert(m["retainedNet"] > 0.99 && m["retainedNet"] < 1.01);
    return true;
}

(:test)
function accelerationAndBinsFixture(logger as Test.Logger) as Boolean {
    var now = 1800000000;
    var event = {"at"=>now-1800,"sport"=>1,"subSport"=>-1,"nearbyDrop"=>null,
        "nearbyHours"=>null,"observedOnly"=>true};
    var a = new AnalyticsAccumulator(now,now-172800,Config.read(),event);
    for (var h = 0; h <= 48; h += 1) {
        var level = h <= 24 ? 10000-h*10 : 9760-(h-24)*30;
        a.add(now-172800+h*3600,level,0);
    }
    var m = AnalyticsEngine.summarize(a,90.4,null,20);
    Test.assert(m["ratePrevious24"] > 0.099 && m["ratePrevious24"] < 0.101);
    Test.assert(m["rate24"] > 0.299 && m["rate24"] < 0.301);
    Test.assert(m["acceleration"] > 199.0 && m["acceleration"] < 201.0);
    Test.assertEqual(m["bins"].size(),6);
    Test.assertEqual(m["insight"],2);
    Test.assert(m["lastActivity"]["nearbyDrop"] != null);
    return true;
}

(:test)
function variableRangeAndConfidenceFixture(logger as Test.Logger) as Boolean {
    var now = 1800000000;
    var a = new AnalyticsAccumulator(now,now-345600,Config.read(),null);
    var rates = [18,26,35,22];
    var level = 10000;
    a.add(now-345600,level,0);
    for (var h = 1; h <= 96; h += 1) {
        level -= rates[(h-1)/24];
        a.add(now-345600+h*3600,level,0);
    }
    var m = AnalyticsEngine.summarize(a,75.76,null,20);
    Test.assertEqual(m["confidence"],"Good");
    Test.assert(m["empiricalDays"] >= 3);
    Test.assert(m["rangeLowDays"] != null && m["rangeHighDays"] != null);
    Test.assert(m["rangeLowDays"] < m["etaDays"] && m["rangeHighDays"] > m["etaDays"]);
    return true;
}

(:test)
function completionMarkerFallbackFixture(logger as Test.Logger) as Boolean {
    var now = 1800000000;
    var event = {"at"=>now-1800,"sport"=>1,"subSport"=>-1,
        "nearbyDrop"=>null,"nearbyHours"=>null,"observedOnly"=>true};
    var a = new AnalyticsAccumulator(now,now-3600,Config.read(),event);
    a.add(now-3600,8000,0);
    a.add(now,7900,0);
    var m = AnalyticsEngine.summarize(a,79.0,null,20);
    Test.assert(m["lastActivity"]["nearbyDrop"] > 0.99);
    Test.assert(m["activityMix"] == null && m["noWorkoutScenario"] == null);
    Test.assertEqual(m["activityStatus"],"completion-marker-only");
    Test.assertEqual(m["insight"],4);
    return true;
}

(:test)
function dstAndLocalPartitionFixture(logger as Test.Logger) as Boolean {
    // 2026-03-08 06:30–08:30 UTC crosses New York's spring clock change.
    var begin = 1772951400;
    var finish = 1772958600;
    var cfg = Config.read();
    cfg["nightStart"] = 23; cfg["nightEnd"] = 7;
    var a = new AnalyticsAccumulator(finish,begin,cfg,null);
    a.add(begin,8000,0);
    a.add(finish,7800,0);
    Test.assertEqual(a.validCount,1);
    Test.assert(a.recent.seconds > 7199);
    Test.assert(a.recent.seconds < 7201);
    Test.assert(a.recent.net > 1.99);
    Test.assert(a.recent.net < 2.01);
    var local = Gregorian.info(new Time.Moment(begin),Time.FORMAT_SHORT);
    if (local.hour == 1) { Test.assert(a.nighttime.seconds > 7199); }
    return true;
}

(:test)
function forecastBoundaryFixture(logger as Test.Logger) as Boolean {
    var now = 1800000000;
    var due = RuntimePredictor.predict(now,20.0,20,0.25,null);
    Test.assertEqual(due["thresholdDays"],0.0);
    Test.assertEqual(due["chargeBy"],now);
    var flat = RuntimePredictor.predict(now,80.0,20,0.0,null);
    Test.assert(flat["etaDays"] == null && flat["chargeBy"] == null);
    var wide = RuntimePredictor.predict(now,70.0,20,0.03,0.02);
    Test.assert(wide["rangeLowDays"] == null && wide["rangeHighDays"] == null);
    return true;
}

(:test)
function eventDedupAndRetentionFixture(logger as Test.Logger) as Boolean {
    Storage.deleteValue("events1");
    var t = Time.now().value();
    Test.assert(ActivityEvents.record(t-600,1,2));
    Test.assert(!ActivityEvents.record(t-570,1,2));
    Test.assert(ActivityEvents.record(t-540,2,3));
    Test.assertEqual((Storage.getValue("events1") as Array).size(),2);
    var last = ActivityAnalyzer.latest(t);
    Test.assertEqual(last["at"],t-540);
    Test.assertEqual(last["sport"],2);
    Test.assert(ActivityEvents.record(t+61,3,4));
    Storage.deleteValue("events1");
    return true;
}

(:test)
function activityToggleAndCacheFixture(logger as Test.Logger) as Boolean {
    Storage.deleteValue(Config.KEY);
    Storage.deleteValue(SummaryStore.KEY);
    Test.assert(Config.setActivity(false));
    Test.assert(!Background.getActivityCompletedEventRegistered());
    Test.assert(Config.setActivity(true));
    Test.assert(Background.getActivityCompletedEventRegistered());
    Test.assert(Config.setTarget(30));
    Test.assert(Config.setNight(22,6));
    var cfg = Config.read();
    Test.assertEqual(cfg["target"],30);
    Test.assertEqual(cfg["nightStart"],22);
    var now = Time.now().value();
    var a = new AnalyticsAccumulator(now,now-86400,cfg,null);
    for (var h = 0; h <= 24; h += 1) { a.add(now-86400+h*3600,8000-h*25,0); }
    var m = AnalyticsEngine.summarize(a,74.0,null,30);
    m["dataAt"] = now; m["stale"] = false;
    SummaryStore.writeModel("8:3",now,m);
    Test.assert(SummaryStore.read("8:3",now) != null);
    Test.assert(SummaryStore.read("8:4",now) == null);
    Test.assert(SummaryStore.read("8:3",now+7201) == null);
    Storage.deleteValue(SummaryStore.KEY);
    Storage.deleteValue(Config.KEY);
    return true;
}

(:test)
function rollbackAndChargingMarkerFixture(logger as Test.Logger) as Boolean {
    var now = 1800000000;
    var event = {"at"=>now-5400,"sport"=>1,"subSport"=>-1,"nearbyDrop"=>null,
        "nearbyHours"=>null,"observedOnly"=>true};
    var a = new AnalyticsAccumulator(now,now-14400,Config.read(),event);
    a.add(now-14400,8000,0);
    a.add(now-10800,7900,0);
    a.add(now-12600,7950,0); // Clock moved backward.
    a.add(now-7200,7850,0);  // First new interval is excluded.
    a.add(now-3600,7800,1);  // Connected.
    a.add(now,7750,0);
    Test.assertEqual(a.validCount,1);
    Test.assert(a.retained.coverage() <= 0.26);
    Test.assert(a.activity["nearbyDrop"] == null);
    return true;
}

(:test)
function viewModelFallbackFixture(logger as Test.Logger) as Boolean {
    var now = 1800000000;
    var a = new AnalyticsAccumulator(now,now-86400,Config.read(),null);
    for (var h = 0; h <= 24; h += 1) { a.add(now-86400+h*3600,8000-h*25,0); }
    var m = AnalyticsEngine.summarize(a,74.0,15.0,20);
    m["stale"] = false; m["dataAt"] = now; m["revision"] = "1:0";
    m["cycleKnown"] = false; m["cycleStart"] = null;
    m["trackingStart"] = now-86400; m["connected"] = false;
    var meta = HistoryStore.metadata();
    var overview = ViewModels.page("overview",m,meta);
    var forecast = ViewModels.page("forecast",m,meta);
    var detail = ViewModels.page("activity",m,meta);
    Test.assert(overview["sinceChargeSeconds"] == null);
    Test.assertEqual(overview["trackingSeconds"],86400);
    Test.assertEqual(forecast["nativeEtaDays"],15.0);
    Test.assert(forecast["noWorkoutScenario"] == null);
    Test.assert(detail["exactDuration"] == null && detail["exactLoss"] == null);
    return true;
}

(:test)
function storedHistoryStreamingFixture(logger as Test.Logger) as Boolean {
    HistoryStore.clear();
    Storage.deleteValue(HistoryStore.META);
    var now = Time.now().value();
    var first = now-7200;
    var meta = HistoryStore.metadata();
    Test.assert(HistoryStore.append(first,8000,0,meta));
    Test.assert(HistoryStore.append(first+3600,7900,0,meta));
    Test.assert(HistoryStore.append(now,7800,0,meta));
    var a = new AnalyticsAccumulator(now,first,Config.read(),null);
    HistoryReader.scan(now,a);
    Test.assertEqual(a.validCount,2);
    Test.assert(a.retained.net > 1.99 && a.retained.net < 2.01);
    Test.assert(a.retained.coverage() > 0.99);
    HistoryStore.clear();
    Storage.deleteValue(HistoryStore.META);
    return true;
}

(:test)
function guardedActivityEstimateFixture(logger as Test.Logger) as Boolean {
    var e = ActivityAnalyzer.boundedEstimate(1800001000,1800002800,
        1800000900,1800003000,8000,7600,0.2,0);
    Test.assert(e != null);
    Test.assert(e["nearbyDrop"] > 3.99 && e["nearbyDrop"] < 4.01);
    Test.assert(e["excess"] > 3.8 && e["excess"] < 4.0);
    Test.assert(ActivityAnalyzer.boundedEstimate(null,1800002800,
        1800000900,1800003000,8000,7600,0.2,0) == null);
    Test.assert(ActivityAnalyzer.boundedEstimate(1800001000,1800002800,
        1800000900,1800003000,8000,7600,0.2,1) == null);
    return true;
}

// Simulator-only profiling fixture. Run by name, then run clearProfileHistory by name.
(:test)
function profileHistoryFill(logger as Test.Logger) as Boolean {
    HistoryStore.clear();
    Storage.deleteValue(HistoryStore.META);
    var now = Time.now().value();
    var cutoff = now-HistoryStore.RETAIN;
    var firstDay = (cutoff/86400).toNumber();
    var lastDay = (now/86400).toNumber();
    var latest = 0;
    var latestLevel = 0;
    for (var day = firstDay; day <= lastDay; day += 1) {
        var data = new [0]b;
        for (var i = 0; i < 72; i += 1) {
            var t = day*86400+i*1200;
            if (t >= cutoff && t <= now) {
                var level = 9000-(((t-cutoff)/3600).toNumber()*10);
                SampleCodec.put(data,t,level,0);
                latest = t; latestLevel = level;
            }
        }
        Storage.setValue(HistoryStore.key(((day%HistoryStore.SLOTS)+HistoryStore.SLOTS)%HistoryStore.SLOTS),
            {"v"=>1,"day"=>day,"data"=>data});
    }
    var m = HistoryStore.metadata();
    m["track"] = cutoff; m["last"] = latest; m["level"] = latestLevel;
    m["start"] = 9000; m["rev"] = 1;
    Storage.setValue(HistoryStore.META,m);
    Test.assert(HistoryStore.count(now) >= 1000);
    logger.debug("Packed history bytes approximately " + HistoryStore.count(now)*7);
    return true;
}

(:test)
function maxHistoryLazyStartupFixture(logger as Test.Logger) as Boolean {
    var v=new MainView();
    v.meta=HistoryStore.quickMetadata();
    var light=v.lightModel();
    Test.assert(light["battery"]!=null);
    Test.assert(!AnalyticsEngine.isPending());
    Test.assertEqual(v.meta["rev"],1);
    // Detailed analytics remains available when its page asks for it.
    var result=null;
    for (var i=0; i<250 && result==null; i+=1) {
        result=AnalyticsEngine.load(v.meta);
    }
    Test.assert(result!=null);
    Test.assert(result["sampleCount"]>=1000);
    logger.debug("Max-history simulator used="+Toybox.System.getSystemStats().usedMemory);
    v.onHide();
    return true;
}

(:test)
function phase7NoHistoryDoesNotStartAnalytics(logger as Test.Logger) as Boolean {
    AnalyticsEngine.release();
    var m=HistoryStore.quickMetadata();
    var oldLast=m["last"];
    m["last"]=0;
    Test.assert(AnalyticsEngine.load(m)==null);
    Test.assert(!AnalyticsEngine.isPending());
    m["last"]=oldLast;
    AnalyticsEngine.release();
    return true;
}

(:test)
function chunkMemoryReserveFixture(logger as Test.Logger) as Boolean {
    Test.assert(!HistoryReader.enoughMemory(HistoryReader.READ_HEADROOM-1));
    Test.assert(HistoryReader.enoughMemory(HistoryReader.READ_HEADROOM));
    Test.assert(HistoryReader.enoughMemory(null));
    return true;
}

(:test)
function phase7ScanStartsAtTrackingBoundary(logger as Test.Logger) as Boolean {
    AnalyticsEngine.release();
    var now=Time.now().value();
    var m=HistoryStore.quickMetadata();
    m["last"]=now-60;
    m["track"]=now-1800;
    m["cycle"]=0;
    m["rev"]=m["rev"]+1000;
    AnalyticsEngine.load(m);
    Test.assert(AnalyticsEngine.pendingDay>=(m["track"]/86400).toNumber());
    AnalyticsEngine.release();
    return true;
}

(:test)
function phase8RepeatedPageWork(logger as Test.Logger) as Boolean {
    var now=Time.now().value();
    var original=Storage.getValue(HistoryStore.META);
    var priorSummary=Storage.getValue(SummaryStore.KEY);
    var meta=HistoryStore.quickMetadata();
    var view=new MainView();
    var initial=System.getSystemStats();
    var start=System.getTimer();
    view.meta=meta;
    view.lightModel();
    logger.debug("Overview read ms="+(System.getTimer()-start)+" used="+initial.usedMemory+" free="+initial.freeMemory+" total="+initial.totalMemory);
    var minFree=initial.freeMemory;
    // The preceding full-history fixture intentionally leaves 15 days in
    // simulator storage. The probe samples between VM calls, not within them.
    for (var lap=0;lap<30;lap+=1) {
        var historyStart=System.getTimer();
        view.key(Toybox.WatchUi.KEY_DOWN);
        var graph=new GraphData(now,HistoryStore.RETAIN);
        var graphPeak=System.getSystemStats().usedMemory;
        while (!graph.done) {
            graph.step();
            var used=System.getSystemStats().usedMemory;
            if (used>graphPeak) { graphPeak=used; }
        }
        Test.assert(!graph.memoryLimited && graph.count>=1000);
        graph=null;
        var historyMs=System.getTimer()-historyStart;
        view.key(Toybox.WatchUi.KEY_DOWN);
        var analyticsStart=System.getTimer();
        var analyticsPeak=System.getSystemStats().usedMemory;
        var model=null;
        for (var i=0;i<125 && model==null;i+=1) {
            model=AnalyticsEngine.load(meta);
            var used=System.getSystemStats().usedMemory;
            if (used>analyticsPeak) { analyticsPeak=used; }
        }
        Test.assert(model!=null && model["sampleCount"]>=1000);
        var drainMs=System.getTimer()-analyticsStart;
        view.key(Toybox.WatchUi.KEY_DOWN);
        var forecastStart=System.getTimer();
        Test.assert(AnalyticsEngine.load(meta)==model);
        var forecastMs=System.getTimer()-forecastStart;
        view.key(Toybox.WatchUi.KEY_DOWN);
        model=null;
        AnalyticsEngine.release();
        var free=System.getSystemStats().freeMemory;
        if (free<minFree) { minFree=free; }
        if (lap==0 || lap==29) {
            logger.debug("Loop "+(lap+1)+" history peak="+graphPeak+" ms="+historyMs+
                " drain peak="+analyticsPeak+" ms="+drainMs+" forecast memo ms="+forecastMs+" end free="+free);
        }
    }
    logger.debug("30-loop lowest end free="+minFree);
    view.onHide();
    if (original==null) { Storage.deleteValue(HistoryStore.META); } else { Storage.setValue(HistoryStore.META,original); }
    if (priorSummary==null) { Storage.deleteValue(SummaryStore.KEY); } else { Storage.setValue(SummaryStore.KEY,priorSummary); }
    return true;
}

(:test)
function clearProfileHistory(logger as Test.Logger) as Boolean {
    HistoryStore.clear();
    Storage.deleteValue(HistoryStore.META);
    Storage.deleteValue("profileUi");
    return true;
}

