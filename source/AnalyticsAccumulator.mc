import Toybox.Time;
import Toybox.Time.Gregorian;

class AnalyticsAccumulator {
    var now;
    var start;
    var nightStart;
    var nightEnd;
    var localUntil;
    var localNight;
    var activity;
    var recent;
    var six;
    (:testSupport) var checkpoint;
    (:testSupport) var checkSeconds;
    (:testSupport) var error;
    var three;
    var retained;
    var previous;
    var bins;
    var days;
    var dayNet;
    var firstDay;
    var nighttime;
    (:testSupport) var observed24;
    (:testSupport) var charging24;
    (:testSupport) var firstSample;
    var priorNight;
    var prevTime;
    var prevLevel;
    var prevFlags;
    var validCount;
    (:testSupport) var rejectedCount;
    (:testSupport) var firstValid;
    (:testSupport) var lastValid;
    var highWater;
    var discontinuity;
    (:testSupport) var sampleCount;
    function initialize(clock, retainedStart, config, event) {
        now = clock; start = retainedStart; activity = event;
        nightStart=config["nightStart"]; nightEnd=config["nightEnd"];
        localUntil=0; localNight=false;
        recent = new RateWindow(now-86400,now);
        six = new RateWindow(now-21600,now);
        three = new RateWindow(now-259200,now);
        retained = new RateWindow(start,now);
        previous = new RateWindow(now-172800,now-86400);
        nighttime = new RateWindow(now-86400,now);
        priorNight = new RateWindow(now-172800,now-86400);
        bins = new [12];
        for (var i=0;i<12;i+=1) { bins[i]=0; }
        firstDay = ((now-HistoryStore.RETAIN)/86400).toNumber();
        // Two scalar arrays replace sixteen heap-allocated RateWindow objects.
        days = new [16]; dayNet = new [16];
        for (var j=0;j<16;j+=1) { days[j]=0; dayNet[j]=0.0; }
        prevTime = null; prevLevel = null; prevFlags = 0;
        validCount = 0;
        highWater = null; discontinuity = false;
        if (self has :initDiagnostics) { initDiagnostics(); }
    }
    function add(t,level,flags) {
        if (!SampleCodec.valid(t,level,flags) || (flags & 240)!=0 || t>now || t<start) { return; }
        if (highWater != null && t <= highWater) {
            if (t == highWater && level == prevLevel && flags == prevFlags) { return; }
            prevTime = t; prevLevel = level; prevFlags = flags;
            discontinuity = true;
            if (self has :diagnosticRejected) { diagnosticRejected(); }
            return;
        }
        if (self has :diagnosticSample) { diagnosticSample(t); }
        if (discontinuity) {
            highWater = t;
            prevTime = t; prevLevel = level; prevFlags = flags;
            discontinuity = false;
            if (self has :diagnosticRejected) { diagnosticRejected(); }
            return;
        }
        if (prevTime != null) {
            if (self has :observeDiagnostic) { observeDiagnostic(t,flags); }
            if (IntervalPolicy.valid(prevTime,prevLevel,prevFlags,t,level,flags)) {
                var drop = IntervalPolicy.drop(prevLevel,level);
                if (self has :scoreDiagnostic) { scoreDiagnostic(t,level); }
                six.add(prevTime,t,drop);
                recent.add(prevTime,t,drop);
                three.add(prevTime,t,drop);
                retained.add(prevTime,t,drop);
                previous.add(prevTime,t,drop);
                if (t>recent.from) { addBins(prevTime,t,drop); }
                var dayIndex = ((prevTime/86400).toNumber())-firstDay;
                if (dayIndex >= 0 && dayIndex < 16) { addDay(dayIndex,prevTime,t,drop); }
                var nextDayIndex = ((t/86400).toNumber())-firstDay;
                if (nextDayIndex != dayIndex && nextDayIndex >= 0 && nextDayIndex < 16) {
                    addDay(nextDayIndex,prevTime,t,drop);
                }
                addLocal(prevTime,t,drop);
                if (activity != null && activity["at"] >= prevTime && activity["at"] <= t && activity["nearbyDrop"]==null) {
                    activity["nearbyDrop"] = drop;
                    activity["nearbyHours"] = (t-prevTime)/3600.0;
                    activity["before"] = prevTime;
                    activity["after"] = t;
                }
                validCount += 1;
                if (self has :diagnosticEligible) { diagnosticEligible(t); }
            } else if (self has :diagnosticRejected) { diagnosticRejected(); }
        }
        prevTime = t; prevLevel = level; prevFlags = flags;
        highWater = t;
    }
    function addBins(a,b,drop) {
        var left=a>recent.from ? a : recent.from;
        var bin=(left-recent.from)/14400;
        // An eligible interval is at most two hours, so it can cross one boundary.
        while (left<b) {
            var edge=recent.from+(bin+1)*14400;
            var right=b<edge ? b : edge;
            var span=right-left;
            var i=bin*2;
            bins[i]+=span;
            bins[i+1]+=drop*span/(b-a);
            left=right;
            bin+=1;
        }
    }
    function binRate(bin,minCoverage,minDrop) {
        var i=bin*2;
        var seconds=bins[i];
        if (seconds<7200 || seconds/14400.0<minCoverage || bins[i+1]<minDrop) { return null; }
        var rate=bins[i+1]*3600.0/seconds;
        return rate>0.02 ? rate : null;
    }
    (:testSupport)
    function initDiagnostics() {
        checkpoint=null; checkSeconds=0; error=null;
        observed24=0; charging24=0; firstSample=null;
        rejectedCount=0; firstValid=null; lastValid=null; sampleCount=0;
    }
    (:testSupport)
    function observeDiagnostic(t,flags) {
        if (t>recent.from && IntervalPolicy.observed(prevTime,t)) {
            var left=prevTime>recent.from ? prevTime : recent.from;
            var span=t-left;
            observed24+=span;
            if ((prevFlags & flags & 1)!=0) { charging24+=span; }
        }
    }
    (:testSupport)
    function diagnosticSample(t) { sampleCount+=1; if (firstSample==null) { firstSample=t; } }
    (:testSupport)
    function diagnosticRejected() { rejectedCount+=1; }
    (:testSupport)
    function diagnosticEligible(t) { if (firstValid==null) { firstValid=prevTime; } lastValid=t; }
    (:testSupport)
    function setCheckpoint(value) { checkpoint=value; }
    (:testSupport)
    function scoreDiagnostic(t,level) {
        if (prevTime>=recent.from && checkpoint!=null && checkpoint[4]>0 && error==null) {
            scoreInterval(t,level);
        }
    }
    (:testSupport)
    function scoreInterval(t,level) {
        var anchor=checkpoint[2];
        if (prevTime<anchor || t>anchor+28800) { return; }
        // A gap, charge edge or ambiguous boundary prevents complete coverage.
        if (prevTime==anchor && prevLevel!=checkpoint[3]) { return; }
        checkSeconds+=t-prevTime;
        if (t>=anchor+21900 && checkSeconds==t-anchor) {
            var projected=checkpoint[3]/100.0-checkpoint[4]*(t-anchor)/86400.0;
            if (projected<0) { projected=0; }
            error=projected-level/100.0;
        }
    }
    function addDay(index,a,b,drop) {
        var left=a>(firstDay+index)*86400 ? a : (firstDay+index)*86400;
        var right=b<(firstDay+index+1)*86400 ? b : (firstDay+index+1)*86400;
        if (right<=left || b<=a) { return; }
        days[index]+=right-left;
        dayNet[index]+=drop*(right-left)/(b-a);
    }
    function addLocal(a,b,drop) {
        var cursor = a>priorNight.from ? a : priorNight.from;
        while (cursor < b) {
            // Intervals arrive chronologically. Reuse the local hour
            // classification until its boundary, then ask Gregorian again
            // so DST and non-integral UTC offsets follow device time.
            if (cursor>=localUntil) {
                var local=Gregorian.info(new Time.Moment(cursor),Time.FORMAT_SHORT);
                localUntil=cursor+3600-local.min*60-local.sec;
                if (localUntil<=cursor || localUntil>cursor+3600) { localUntil=cursor+3600; }
                var hour=local.hour;
                localNight=nightStart<nightEnd ? (hour>=nightStart && hour<nightEnd) :
                    (hour>=nightStart || hour<nightEnd);
            }
            var end=localUntil<b ? localUntil : b;
            var segmentDrop=drop*(end-cursor)/(b-a);
            if (localNight) {
                nighttime.add(cursor,end,segmentDrop);
                priorNight.add(cursor,end,segmentDrop);
            }
            cursor = end;
        }
    }
}
