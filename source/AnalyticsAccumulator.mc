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
    var checkpoint;
    var checkSeconds;
    var error;
    var three;
    var retained;
    var previous;
    var bins;
    var days;
    var dayNet;
    var firstDay;
    var nighttime;
    var observed24;
    var charging24;
    var firstSample;
    var priorNight;
    var prevTime;
    var prevLevel;
    var prevFlags;
    var validCount;
    var rejectedCount;
    var firstValid;
    var lastValid;
    var highWater;
    var discontinuity;
    var sampleCount;
    function initialize(clock, retainedStart, config, event) {
        now = clock; start = retainedStart; activity = event;
        nightStart=config["nightStart"]; nightEnd=config["nightEnd"];
        localUntil=0; localNight=false;
        recent = new RateWindow(now-86400,now);
        six = new RateWindow(now-21600,now);
        checkpoint=null; checkSeconds=0; error=null;
        three = new RateWindow(now-259200,now);
        retained = new RateWindow(start,now);
        previous = new RateWindow(now-172800,now-86400);
        nighttime = new RateWindow(now-86400,now);
        observed24=0; charging24=0; firstSample=null;
        priorNight = new RateWindow(now-172800,now-86400);
        bins = [];
        for (var i = 0; i < 6; i += 1) { bins.add(new RateWindow(now-86400+i*14400,now-86400+(i+1)*14400)); }
        firstDay = ((now-HistoryStore.RETAIN)/86400).toNumber();
        // Two scalar arrays replace sixteen heap-allocated RateWindow objects.
        days = new [16]; dayNet = new [16];
        for (var j = 0; j < 16; j += 1) { days[j]=0.0; dayNet[j]=0.0; }
        prevTime = null; prevLevel = null; prevFlags = 0;
        validCount = 0; rejectedCount = 0; firstValid = null; lastValid = null;
        highWater = null; discontinuity = false;
        sampleCount = 0;
    }
    function add(t,level,flags) {
        if (!SampleCodec.valid(t,level,flags) || (flags & 240)!=0 || t>now || t<start) { return; }
        if (highWater != null && t <= highWater) {
            if (t == highWater && level == prevLevel && flags == prevFlags) { return; }
            prevTime = t; prevLevel = level; prevFlags = flags;
            discontinuity = true; rejectedCount += 1;
            return;
        }
        sampleCount+=1;
        if (firstSample==null) { firstSample=t; }
        if (discontinuity) {
            highWater = t;
            prevTime = t; prevLevel = level; prevFlags = flags;
            discontinuity = false; rejectedCount += 1;
            return;
        }
        if (prevTime != null) {
            if (t>recent.from && IntervalPolicy.observed(prevTime,t)) {
                var left=prevTime>recent.from ? prevTime : recent.from;
                var span=t-left;
                observed24+=span;
                if ((prevFlags & flags & 1)!=0) { charging24+=span; }
            }
            if (IntervalPolicy.valid(prevTime,prevLevel,prevFlags,t,level,flags)) {
                var drop = IntervalPolicy.drop(prevLevel,level);
                if (prevTime>=recent.from) {
                    if (self has :scoreInterval && checkpoint!=null && checkpoint[4]>0 && error==null) { scoreInterval(t,level); }
                }
                six.add(prevTime,t,drop);
                recent.add(prevTime,t,drop);
                three.add(prevTime,t,drop);
                retained.add(prevTime,t,drop);
                previous.add(prevTime,t,drop);
                for (var i = 0; i < 6; i += 1) { bins[i].add(prevTime,t,drop); }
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
                if (firstValid == null) { firstValid = prevTime; }
                lastValid = t;
            } else { rejectedCount += 1; }
        }
        prevTime = t; prevLevel = level; prevFlags = flags;
        highWater = t;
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
