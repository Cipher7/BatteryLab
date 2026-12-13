// Foreground only. Each column stores two extrema, the selected real reading,
// and its exact offset in the window. Zero encoded minimum means no sample.
class GraphData {
    const COLUMNS = 96;
    const WIDTH = 9;
    var fromTime; var toTime; var columns;
    var day; var lastDay; var record; var data; var done; var count; var memoryLimited;
    var fitted;
    var firstLevel; var lastLevel; var firstTime; var lastTime;
    function initialize(now,seconds) {
        toTime=now; fromTime=now-seconds;
        columns=new [864]b;
        day=(fromTime/86400).toNumber(); lastDay=(now/86400).toNumber();
        record=0; data=null; done=false; count=0; memoryLimited=false; fitted=false;
        firstLevel=null; lastLevel=null; firstTime=null; lastTime=null;
    }
    function getLevel(p) { return (columns[p]<<8)|columns[p+1]; }
    function setLevel(p,v) { columns[p]=(v>>8)&255; columns[p+1]=v&255; }
    function low(col) { return ((getLevel(col*WIDTH)&16383)-1)/100.0; }
    function high(col) { return getLevel(col*WIDTH+2)/100.0; }
    function level(col) { return (getLevel(col*WIDTH+4)&16383)/100.0; }
    function at(col) {
        var p=col*WIDTH+6;
        return fromTime+((columns[p]<<16)|(columns[p+1]<<8)|columns[p+2]);
    }
    function populated(col) { return getLevel(col*WIDTH)!=0; }
    function hasBoundary(col) { return (getLevel(col*WIDTH+4)&16384)!=0; }
    function charging(col) { return (getLevel(col*WIDTH)&32768)!=0; }
    function add(t,v) { addReading(t,v,0); }
    function addReading(t,v,flags) {
        if (firstTime==null || t<firstTime) { firstTime=t; firstLevel=v/100.0; }
        if (lastTime==null || t>=lastTime) { lastTime=t; lastLevel=v/100.0; }
        var offset=t-fromTime;
        var col=offset*COLUMNS/(toTime-fromTime);
        if (col>=COLUMNS) { col=COLUMNS-1; }
        var p=col*WIDTH;
        var encoded=getLevel(p);
        var minimum=encoded&16383;
        if (minimum==0 || v+1<minimum) { minimum=v+1; }
        setLevel(p,minimum|(encoded&32768)|((flags&1)!=0 ? 32768 : 0));
        if (encoded==0 || v>getLevel(p+2)) { setLevel(p+2,v); }
        if (encoded==0 || t>=at(col)) {
            setLevel(p+4,v|((flags&13)!=0 ? 16384 : 0));
            columns[p+6]=(offset>>16)&255;
            columns[p+7]=(offset>>8)&255;
            columns[p+8]=offset&255;
        }
        count+=1;
    }
    function step() {
        if (done) { return; }
        if (data==null) {
            data=HistoryReader.dayData(day);
            if (data==null) { memoryLimited=true; done=true; return; }
        }
        var end=record+24;
        if (end>HistoryStore.LIMIT) { end=HistoryStore.LIMIT; }
        for (var r=record; r<end && r*7+7<=data.size(); r+=1) {
            var offset=r*7;
            if (!SampleCodec.good(data,offset)) { continue; }
            var t=SampleCodec.time(data,offset);
            if (t>=fromTime && t<=toTime && (t/86400).toNumber()==day) {
                addReading(t,SampleCodec.level(data,offset),data[offset+6]);
            }
        }
        record=end;
        if (end>=HistoryStore.LIMIT || end*7>=data.size()) { day+=1; record=0; data=null; }
        if (day>lastDay) { finish(); }
    }
    function finish() {
        // Remap only when the useful span occupies less than half the
        // requested window. Reread those days, reusing the same buffer.
        if (!fitted && count>0 && (lastTime-firstTime)*2<toTime-fromTime) {
            fromTime=firstTime;
            toTime=lastTime==firstTime ? lastTime+1 : lastTime;
            day=fromTime/86400; lastDay=toTime/86400;
            for (var i=0;i<columns.size();i+=1) { columns[i]=0; }
            count=0; firstTime=null; lastTime=null; fitted=true;
            return;
        }
        done=true;
    }
    function next(col,direction) {
        for (var i=col+direction;i>=0 && i<COLUMNS;i+=direction) {
            if (populated(i)) { return i; }
        }
        return col;
    }
    function nearest(col) {
        if (col<0) { col=0; } if (col>=COLUMNS) { col=COLUMNS-1; }
        for (var delta=0; delta<COLUMNS; delta+=1) {
            var a=col-delta; var b=col+delta;
            if (a>=0 && populated(a)) { return a; }
            if (b<COLUMNS && populated(b)) { return b; }
        }
        return null;
    }
}
