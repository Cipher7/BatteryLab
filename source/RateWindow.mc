class RateWindow {
    var from;
    var to;
    var seconds;
    var net;
    function initialize(a,b) {
        from = a; to = b; seconds = 0.0; net = 0.0;
    }
    function add(a,b,drop) {
        var left = a > from ? a : from;
        var right = b < to ? b : to;
        if (right <= left || b <= a) { return; }
        var span = right-left;
        seconds += span;
        net += drop * span / (b-a);
    }
    function coverage() {
        if (to <= from) { return 0.0; }
        return seconds / (to-from);
    }
    function rate(minCoverage, minDrop) {
        if (to <= from || seconds < 7200 || coverage() < minCoverage || net < minDrop) { return null; }
        var r = net * 3600.0 / seconds;
        return r > 0.02 ? r : null;
    }
}
