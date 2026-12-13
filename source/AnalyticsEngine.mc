import Toybox.System;
import Toybox.Time;
import Toybox.Lang;

// Foreground only. A single streaming pass builds bounded view models.
module AnalyticsEngine {
    var memo = null;
    var memoRevision = -1;
    var memoBattery = -1;
    var memoConnected = false;
    var memoTime = 0;
    var pending = null;
    var pendingDay = 0;
    var pendingRecord = 0;
    var pendingData = null;
    var pendingLastDay = 0;
    var pendingToken = null;
    var pendingBattery = -1;
    var pendingDatasetRev = -1;
    var pendingNative = null;
    var pendingTarget = 20;
    var memoryLimited = false;
    var revisionChanged = false;
    function cancel() {
        pending=null; pendingData=null; pendingToken=null;
    }
    function release() {
        cancel(); memo=null; memoRevision=-1; memoryLimited=false;
    }
    function isPending() { return pending != null; }
    function load(m) {
        // A draw slice carries one stable snapshot. A key action refreshes
        // metadata and a changed revision cancels stale work.
        if (pending!=null && pendingDatasetRev!=m["rev"]) { cancel(); }
        if (pending==null) {
            memoryLimited=false; revisionChanged=false;
            var now=Time.now().value();
            var stats=System.getSystemStats();
            if (stats==null || stats.battery==null || stats.battery<0 || stats.battery>100 ||
                !(m["last"] instanceof Number) || m["last"]<=0) { return null; }
            var encoded=(stats.battery*100+0.5).toNumber();
            var cfg=Config.read();
            var token=SummaryStore.token(m,cfg["rev"]);
            var connected=stats.charging==true;
            if (memo!=null && memoRevision instanceof String && memoRevision.equals(token) &&
                memoBattery==encoded && memoConnected==connected && now>=memoTime && now-memoTime<300) {
                return memo;
            }
            memo=null; memoRevision=-1;
            var start=now-HistoryStore.RETAIN;
            if (m["track"] instanceof Number && m["track"]>start && m["track"]<=now) { start=m["track"]; }
            if (m["cycle"] instanceof Number && m["cycle"]>start && m["cycle"]<=now) { start=m["cycle"]; }
            var event=cfg["activity"] ? ActivityAnalyzer.latest(now) : null;
            pending=new AnalyticsAccumulator(now,start,cfg,event);
            if (AnalyticsEngine has :readCheckpoint) { pending.checkpoint=readCheckpoint(m["cycle"],now,start); }
            pendingDay=(start/86400).toNumber();
            pendingRecord=0;
            pendingLastDay=(now/86400).toNumber();
            pendingToken=token; pendingBattery=encoded;
            pendingDatasetRev=m["rev"]; pendingTarget=cfg["target"];
            pendingNative=null;
            if (stats has :batteryInDays && stats.batteryInDays!=null && stats.batteryInDays>0) {
                pendingNative=stats.batteryInDays;
            }
            // Let the setup snapshot go before a guarded read. Timer slices
            // also avoid carrying the first frame's graphics context.
            return null;
        }
        if (pendingDay <= pendingLastDay) {
            if (pendingData == null) {
                pendingData = HistoryReader.dayData(pendingDay);
                if (pendingData == null) { memoryLimited=true; cancel(); return null; }
            }
            var nextRecord = HistoryReader.scanByteSlice(pending.now,pendingDay,pendingData,pendingRecord,24,pending);
            if (nextRecord < 0) { pendingDay += 1; pendingRecord = 0; pendingData = null; }
            else { pendingRecord = nextRecord; }
        }
        if (pendingDay <= pendingLastDay) { return null; }
        var acc=pending;
        pending=null;
        var now=acc.now;
        var token=pendingToken;
        var encoded=pendingBattery;
        var model=summarize(acc,encoded/100.0,pendingNative,pendingTarget);
        // A background append can overlap the scan. Discard mixed revisions
        // before publishing a personalized estimate or caching graph-derived metrics.
        var latest=HistoryStore.quickMetadata();
        if (!SummaryStore.token(latest,Config.read()["rev"]).equals(token)) {
            cancel(); revisionChanged=true; return null;
        }
        model["dataAt"]=m["last"];
        model["stale"]=now-m["last"]>7200 || m["last"]>now+300;
        var live=System.getSystemStats();
        model["connected"]=live.charging==true;
        if (model["stale"] || model["connected"]) {
            model["dailyDrain"] = null;
            model["fullDays"] = null;
            model["etaDays"] = null;
            model["thresholdDays"] = null;
            model["chargeBy"] = null;
            model["rangeLowDays"] = null;
            model["rangeHighDays"] = null;
            model["insight"] = null;
        }
        if (AnalyticsEngine has :saveCheckpoint) {
            if (!model["stale"] && !model["connected"]) { saveCheckpoint(acc,m,model["dailyDrain"]); }
        }
        acc=null;
        SummaryStore.writeModel(token,now,model);
        memo = model; memoRevision = token; memoBattery = encoded;
        memoConnected = model["connected"]; memoTime = now;
        cancel();
        return model;
    }
    function secondaryRate(seconds,net) {
        if (seconds<21600 || net<0.3) { return null; }
        var rate=net*3600.0/seconds;
        return rate > 0.02 ? rate : null;
    }
    function nightRate(window) {
        if (window.seconds < 14400 || window.net < 0.2) { return null; }
        var rate = window.net*3600.0/window.seconds;
        return rate > 0.02 ? rate : null;
    }
    function summarize(acc,battery,nativeEta,target) {
        var r24 = acc.recent.rate(0.5,0.5);
        var rPrevious = acc.previous.rate(0.5,0.5);
        // Mutually exclusive evidence bands. Differencing nested sums
        // keeps each interval in one band without another history pass.
        var shortRate=band(acc.six,null,21600,14400);
        var yesterday=band(acc.recent,acc.six,64800,21600);
        var middle=band(acc.three,acc.recent,172800,43200);
        var older=band(acc.retained,acc.three,acc.now-acc.start-259200,86400);
        var baseline=middle!=null && middle>0.02 ? middle :
            older!=null && older>0.02 ? older : yesterday;
        var change=0;
        if (shortRate!=null && baseline!=null && baseline>0.02) {
            var b4=acc.bins[4].rate(0.65,0.15);
            var b5=acc.bins[5].rate(0.65,0.15);
            if (b4!=null && b5!=null) {
                if (b4>1.45*baseline && b5>1.45*baseline) { change=1; }
                if (b4<0.70*baseline && b5<0.70*baseline) { change=-1; }
            }
            // A single fast or slow interval cannot dominate a supported baseline.
            var floor=baseline*(change<0 ? 0.25 : 0.5);
            var ceiling=baseline*(change>0 ? 2.5 : 1.5);
            if (shortRate<floor) { shortRate=floor; }
            if (shortRate>ceiling) { shortRate=ceiling; }
        }
        var weight=0.0; var weighted=0.0;
        if (shortRate!=null) {
            var w=(change!=0 ? 1.45 : 0.32)*acc.six.coverage();
            weight+=w; weighted+=w*shortRate;
        }
        if (yesterday!=null) {
            var w=0.34*(acc.recent.seconds-acc.six.seconds)/64800.0;
            weight+=w; weighted+=w*yesterday;
        }
        if (middle!=null) {
            var w=0.23*(acc.three.seconds-acc.recent.seconds)/172800.0;
            weight+=w; weighted+=w*middle;
        }
        if (older!=null) {
            var w=0.11*(acc.retained.seconds-acc.three.seconds)/(acc.now-acc.start-259200);
            weight+=w; weighted+=w*older;
        }
        var rate=weight>0 ? weighted/weight : null;
        if (acc.retained.net<0.5 || acc.recent.seconds<14400 || rate==null || rate<=0.02) { rate=null; }
        var dailyRates = [];
        for (var i = 0; i < acc.days.size(); i += 1) {
            var dayStart=(acc.firstDay+i)*86400;
            if (dayStart+86400 <= acc.now && dayStart >= acc.start &&
                acc.days[i]>=43200 && acc.dayNet[i]>=0.5) {
                var dayRate=acc.dayNet[i]*3600.0/acc.days[i];
                if (dayRate>0.02) { dailyRates.add(dayRate); }
            }
        }
        var variation = RuntimePredictor.empiricalVariation(dailyRates);
        var confidence = "Learning";
        var elapsed = acc.retained.seconds;
        if (rate != null && elapsed >= 21600 && acc.validCount>=4 && acc.retained.net >= 0.5 &&
            acc.retained.coverage() >= 0.35) { confidence = "Provisional"; }
        if (rate != null && elapsed >= 86400 && acc.retained.net >= 1.0 &&
            acc.retained.coverage() >= 0.5) { confidence = "Limited"; }
        if (rate != null && elapsed >= 259200 && acc.retained.net >= 3.0 &&
            acc.retained.coverage() >= 0.65 && dailyRates.size() >= 3 &&
            variation != null && variation/rate <= 0.35 && change==0) { confidence = "Good"; }
        var estimate=confidence.equals("Learning") ? null : rate;
        var acceleration = null;
        if (r24 != null && rPrevious != null && rPrevious > 0.05) {
            acceleration = 100.0*(r24-rPrevious)/rPrevious;
        }
        var bins = [];
        for (var j = 0; j < acc.bins.size(); j += 1) {
            var b = acc.bins[j];
            var br = b.rate(0.5,0.2);
            // The view and cache need only the six rates; avoid six dictionaries.
            bins.add(br == null ? null : br*24.0);
        }
        var nr = nightRate(acc.nighttime);
        var np = nightRate(acc.priorNight);
        var nc = null;
        if (nr != null && np != null && np > 0.1) { nc = 100.0*(nr-np)/np; }
        var model = {"target"=>target,"confidence"=>confidence,
            "dailyDrain"=>estimate==null ? null : estimate*24.0,
            "covered24"=>acc.recent.seconds,"estChange"=>change,
            "rate24"=>r24,"recentNet"=>acc.recent.net,
            "acceleration"=>acceleration,"bins"=>bins,
            "dayRate"=>secondaryRate(acc.recent.seconds-acc.nighttime.seconds,acc.recent.net-acc.nighttime.net),"nightRate"=>nr,
            "nightChange"=>nc,"nativeEtaDays"=>nativeEta,"lastActivity"=>acc.activity};
        if (AnalyticsEngine has :addTestMetrics) {
            addTestMetrics(model,acc,battery,rate,variation,dailyRates.size());
        }
        RuntimePredictor.apply(model,acc.now,battery,target,estimate,
            confidence.equals("Good") ? variation : null);
        model["insight"]=InsightEngine.choose(model,acc.now,nr,np);
        if (AnalyticsEngine has :addTestMetrics) {
            model["recentCoverage"]=acc.recent.coverage();
            model["charging24"]=acc.charging24;
            model["observed24"]=acc.observed24;
            model["span24"]=acc.firstSample!=null && acc.highWater>acc.recent.from ?
                acc.highWater-(acc.firstSample>acc.recent.from ? acc.firstSample : acc.recent.from) : 0;
            model["ratePrevious24"]=rPrevious;
        }
        return model;
    }
    function band(window,inner,span,minSeconds) {
        var seconds=window.seconds-(inner==null ? 0 : inner.seconds);
        if (span<=0 || seconds<minSeconds || seconds<span*0.35) { return null; }
        return (window.net-(inner==null ? 0 : inner.net))*3600.0/seconds;
    }
    // One foreground-only checkpoint: version, cycle, anchor, level,
    // rate/day, evaluations, mean absolute error, signed bias, last score.
    (:testSupport)
    function readCheckpoint(cycle,now,start) {
        var c=Toybox.Application.Storage.getValue("eval9");
        if (!(c instanceof Array) || c.size()!=9 || c[0]!=1 || c[1]!=cycle) { return null; }
        if (!(c[2] instanceof Number) || !(c[3] instanceof Number) || !(c[4] instanceof Float) ||
            !(c[5] instanceof Number) || !(c[6] instanceof Float) || !(c[7] instanceof Float) ||
            !(c[8] instanceof Number) || c[2]<start || c[2]>now || c[3]<0 || c[3]>10000 ||
            c[4]<0 || c[5]<0 || c[5]>32 || c[8]>now) { return null; }
        return c;
    }
    (:testSupport)
    function saveCheckpoint(acc,m,rate) {
        var c=acc.checkpoint;
        if (c!=null && c[4]>0 && acc.error==null && acc.now-c[2]<=28800) { return; }
        var scored=acc.error!=null;
        var issue=rate!=null && (m["flags"] & 13)==0 &&
            m["last"]==acc.highWater && acc.now-m["last"]<=300;
        if (!scored && !issue) { return; }
        var count=c==null ? 0 : c[5];
        var mae=c==null ? 0.0 : c[6];
        var bias=c==null ? 0.0 : c[7];
        var scoredAt=c==null ? 0 : c[8];
        if (scored) {
            if (count<32) { count+=1; }
            var e=acc.error;
            mae+=((e<0 ? -e : e)-mae)/count;
            bias+=(e-bias)/count;
            scoredAt=acc.now;
        }
        Toybox.Application.Storage.setValue("eval9",[1,m["cycle"],
            issue ? m["last"] : acc.now,issue ? m["level"] : 0,
            issue ? rate : 0.0,count,mae,bias,scoredAt]);
    }
    (:testSupport)
    function addTestMetrics(model,acc,battery,rate,variation,days) {
        model["now"]=acc.now; model["battery"]=battery; model["unit"]="percentage-points/hour";
        model["rate"]=rate; model["rate3d"]=acc.three.rate(0.4,1.0); model["rateRetained"]=acc.retained.rate(0.35,0.5);
        model["retainedNet"]=acc.retained.net; model["retainedCoverage"]=acc.retained.coverage();
        model["retainedHours"]=acc.retained.seconds/3600.0;
        model["empiricalDays"]=days; model["variation"]=variation; model["validIntervals"]=acc.validCount;
        model["sampleCount"]=acc.sampleCount; model["rejectedIntervals"]=acc.rejectedCount;
        model["firstValid"]=acc.firstValid; model["lastValid"]=acc.lastValid;
        model["activityStatus"]="completion-marker-only";
    }

}
