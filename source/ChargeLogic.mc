import Toybox.Lang;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;

(:background)
module ChargeLogic {
    const MAX_BRACKET = 7200;
    const ZERO_GAP = 2400;
    function localDay(t) {
        var d=Gregorian.info(new Time.Moment(t),Time.FORMAT_SHORT);
        return d.year*512+d.month*32+d.day;
    }
    function validDaily(d) {
        return d instanceof Array && d.size()==5 && d[0] instanceof Number &&
            d[1] instanceof Number && d[2] instanceof Number && d[2]>=0 &&
            d[3] instanceof Number && d[3]>=-1 && d[3]<=10000 && d[4] instanceof Boolean;
    }
    function today(m,now) {
        var d=m["chargingDay"];
        if (!validDaily(d) || m["last"]>now || d[0]!=localDay(now) ||
            d[1]!=System.getClockTime().timeZoneOffset) { return null; }
        return d[2]>0 || (d[4] && now-m["last"]<=ZERO_GAP) ? d[2] : null;
    }
    // Committed with the existing metadata. No second storage writer or charge detector.
    // Local date, standard offset, gain (centipoints), connected high-water level, zero coverage.
    function record(m,now,level,connected,wasConnected) {
        var day=localDay(now);
        var zone=System.getClockTime().timeZoneOffset;
        var d=m["chargingDay"];
        var elapsed=now-m["last"];
        var forward=m["last"]>0 && elapsed>0 && m["recovered"]!=1;
        var known=validDaily(d) && d[1]==zone;
        var sameDay=known && d[0]==day;
        var shortPair=forward && elapsed<=ZERO_GAP && connected==wasConnected;
        var gain=sameDay ? d[2] : 0;
        var high=connected ? level : -1;
        if (known && connected && wasConnected && d[3]>=0) {
            // Preserve the peak through dips, including a dip on either side of midnight.
            if (level>d[3]) {
                if (sameDay && forward && elapsed<=MAX_BRACKET) { gain+=level-d[3]; }
            } else { high=d[3]; }
        }
        var covered=shortPair && (sameDay ? d[4] :
            known && !connected && d[0]<day);
        if (sameDay) { d[2]=gain; d[3]=high; d[4]=covered; }
        else { m["chargingDay"]=[day,zone,gain,high,covered]; }
    }
    function meaningful(initial, finalLevel, threshold) {
        return initial instanceof Number && finalLevel instanceof Number &&
            initial >= 0 && initial <= 10000 && finalLevel >= 0 && finalLevel <= 10000 &&
            finalLevel - initial >= threshold * 100;
    }
    function probable(previous, current, elapsed) {
        return previous instanceof Number && current instanceof Number &&
            elapsed >= 3600 && current - previous >= 500;
    }
}
