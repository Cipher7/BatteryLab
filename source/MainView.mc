import Toybox.Graphics;
import Toybox.WatchUi;
import Toybox.Timer;
import Toybox.Time;
import Toybox.System;
import Toybox.Application.Storage;

class MainView extends WatchUi.View {
    var pageIndex; var screen; var settingsIndex; var choice; var graph; var graphRange; var cursor;
    var timer; var model; var meta; var markerTime; var retryAllowed;
    function initialize() {
        View.initialize(); pageIndex=0; screen="main"; settingsIndex=0; choice=0;
        graph=null; graphRange=2; cursor=95; markerTime=null;
        timer=null; model=null; meta=null; retryAllowed=true;
    }
    function onHide() {
        stopTimer(); timer=null;
        AnalyticsEngine.release(); graph=null; model=null; meta=null; retryAllowed=true;
    }
    function nextSlice() {
        if (graph!=null && !graph.done) {
            graph.step();
            if (!graph.done) { schedule(); return; }
        } else if (AnalyticsEngine.isPending()) {
            model=AnalyticsEngine.load(null);
            if (AnalyticsEngine.isPending()) { schedule(); return; }
            if (AnalyticsEngine.memoryLimited) { retryAllowed=false; }
        }
        WatchUi.requestUpdate();
    }
    function stopTimer() { if (timer!=null) { timer.stop(); } }
    function schedule() {
        if (timer==null) { timer=new Timer.Timer(); }
        timer.stop();
        timer.start(method(:nextSlice),60,false);
    }
    function currentName() {
        if (pageIndex==0) { return "BATTERY"; }
        if (pageIndex==1) { return "HISTORY"; }
        if (pageIndex==2) { return "DRAIN"; }
        return "FORECAST";
    }
    function onUpdate(dc) {
        UiKit.clear(dc);
        if (screen.equals("settings") || screen.equals("setting") || screen.equals("confirm") || screen.equals("about") || screen.equals("data")) {
            AnalyticsEngine.release(); graph=null; model=null;
            drawSettings(dc); return;
        }
        if (meta==null && graph==null && model==null && !AnalyticsEngine.isPending() &&
            Storage.getValue("reset1") != null) {
            UiKit.header(dc,"BATTERY",batteryText());
            UiKit.info(dc,"RESET REQUESTED","PENDING","Next sample");
            return;
        }
        if (screen.equals("main") && pageIndex==0) {
            AnalyticsEngine.release(); graph=null;
            meta=HistoryStore.quickMetadata();
            model=lightModel(); overview(dc);
            model=null; meta=null;
            return;
        }
        if (screen.equals("main") && pageIndex==1 || screen.equals("inspect")) {
            AnalyticsEngine.release();
            model=null;
            history(dc,screen.equals("inspect"));
            if (graph!=null && !graph.done) { schedule(); }
            return;
        }
        graph=null;
        if (retryAllowed && model==null && !AnalyticsEngine.isPending()) {
            model=AnalyticsEngine.load(HistoryStore.quickMetadata());
        }
        if (AnalyticsEngine.memoryLimited) { retryAllowed=false; }
        if (model==null) {
            UiKit.header(dc,currentName(),batteryText());
            if (AnalyticsEngine.memoryLimited) { UiKit.info(dc,"Try again","Memory","Reopen page"); }
            else if (!AnalyticsEngine.isPending()) {
                if (pageIndex==3) { learningOverview(dc); }
                else { UiKit.line(dc,88,"Need data",UiKit.VALUE); }
            }
            else { UiKit.line(dc,88,"Calculating",UiKit.VALUE); }
            if (AnalyticsEngine.isPending()) { schedule(); }
            return;
        }
        if (screen.equals("main")) {
            if (pageIndex==2) { drain(dc); }
            else { forecast(dc); }
        } else if (screen.equals("drainDetail")) { drainDetail(dc); }
        else if (screen.equals("activity")) { activity(dc); }
        else if (screen.equals("scenario")) { scenario(dc); }
        else if (screen.equals("insight")) { insight(dc); }
    }
    function lightModel() {
        var s=System.getSystemStats();
        var now=Time.now().value();
        var battery=s!=null && s.battery!=null && s.battery>=0 && s.battery<=100 ? s.battery : null;
        var garminDays=null;
        if (s!=null && s has :batteryInDays && s.batteryInDays!=null && s.batteryInDays>0) { garminDays=s.batteryInDays; }
        var connected=s!=null && s.charging==true;
        var cfg=Config.read();
        var cache=SummaryStore.read(SummaryStore.token(meta,cfg["rev"]),now);
        var eta=SummaryStore.eta(cache,battery);
        var daily=eta==null ? null : cache["daily"];
        return {"now"=>now,"battery"=>battery,"nativeEtaDays"=>garminDays,
            "connected"=>connected,"etaDays"=>connected ? null : eta,
            "dailyDrain"=>connected ? null : daily,
            "confidence"=>cache==null ? "Learning" : cache["confidence"],
            "needsForecast"=>cache==null && meta["track"]>0 && now-meta["track"]>=21600};
    }
    function nativeEta() {
        var stats=System.getSystemStats();
        return stats has :batteryInDays && stats.batteryInDays!=null && stats.batteryInDays>0 ? stats.batteryInDays : null;
    }
    function batteryText() {
        var s=System.getSystemStats();
        return s==null || s.battery==null ? "" : s.battery.format("%.0f")+"%";
    }
    function overview(dc) {
        UiKit.headerAt(dc,"BATTERY",UiKit.value(model["battery"],"%.0f","%"),19);
        var state=overviewState();
        if (state.equals("charging")) { chargingOverview(dc); }
        else { normalOverview(dc); }
    }
    function overviewState() {
        if (model["connected"]) { return "charging"; }
        return model["etaDays"]==null ? "learning" : "normal";
    }
    function learningOverview(dc) {
        var eta=model==null ? nativeEta() : model["nativeEtaDays"];
        var status=model!=null && model["connected"] ? "Charging" :
            model!=null && model["needsForecast"] ? "See Forecast" : "Learning";
        if (eta!=null) {
            UiKit.line(dc,63,UiKit.garminDays(eta),UiKit.HERO);
            UiKit.line(dc,96,"Garmin",UiKit.LABEL);
            UiKit.separator(dc,120);
            UiKit.line(dc,129,status,UiKit.LABEL);
        } else {
            UiKit.line(dc,83,status,UiKit.VALUE);
        }
    }
    function normalOverview(dc) {
        var eta=model["etaDays"];
        var nativeEta=model["nativeEtaDays"];
        if (eta!=null) {
            overviewSource(dc,"Provisional".equals(model["confidence"]) ? "Provisional" : "Remaining");
            UiKit.line(dc,66,UiKit.estimate(eta,model["confidence"]),UiKit.HERO);
            var drain=model["dailyDrain"];
            if (!UiKit.metricRow(dc,97,"Drain",UiKit.value(drain,"%.1f","%/day"))) {
                UiKit.metricRow(dc,97,"Drain",UiKit.value(drain,"%.1f","%/d"));
            }
        } else {
            var status=model["needsForecast"] ? "See Forecast" : "Learning";
            if (nativeEta!=null) {
                overviewSource(dc,"Garmin");
                UiKit.line(dc,66,UiKit.garminDays(nativeEta),UiKit.HERO);
                UiKit.line(dc,97,status,UiKit.VALUE);
            } else {
                UiKit.line(dc,66,status,UiKit.HERO);
            }
        }
        var plugged="N/A";
        var today="N/A";
        var now=model["now"];
        var pluggedAge=null;
        if (meta!=null && now!=null) {
            var session=meta["session"];
            if (session instanceof Number && session>0 && session<=now) {
                pluggedAge=now-session;
                plugged=pluggedAge<60 ? "<1m" : "~"+UiKit.duration(pluggedAge);
            }
            var gain=ChargeLogic.today(meta,now);
            if (gain!=null) {
                today=gain==0 ? "0pt" : gain<100 ? "<1pt" : "+"+(gain/100.0).format("%.0f")+"pt";
            }
        }
        if (!UiKit.metricRow(dc,121,"Plugged",plugged) && pluggedAge!=null) {
            var shortAge=pluggedAge>=86400 ? (pluggedAge/86400).toNumber()+"d" : UiKit.age(pluggedAge);
            UiKit.metricRow(dc,121,"Plugged","~"+shortAge);
        }
        if (!UiKit.metricRow(dc,145,"Today",today) &&
            !UiKit.metricRow(dc,145,"Today",today.substring(1,today.length()))) {
            // The label already implies a gain, so preserve its units if the plus will not fit.
            UiKit.line(dc,145,"Day "+today,UiKit.LABEL);
        }
    }
    function overviewSource(dc,label) {
        UiKit.inBox(dc,43,label,UiKit.LABEL,24,109,Graphics.TEXT_JUSTIFY_LEFT);
    }
    function chargingOverview(dc) {
        dc.drawLine(86,72,95,72); dc.drawLine(95,72,89,82);
        dc.drawLine(89,82,97,82); dc.drawLine(97,82,82,94);
        UiKit.line(dc,96,"Charging",UiKit.HERO);
        UiKit.line(dc,131,chargingStatus(),UiKit.VALUE);
    }
    function chargingStatus() {
        var session=meta["session"];
        if (meta["connected"]!=1 || session<=0 || session>model["now"]) { return "Power on"; }
        var duration=UiKit.age(model["now"]-session);
        var initial=meta["sessionLevel"];
        if (initial>=0 && model["battery"]!=null) {
            var gain=model["battery"]-initial/100.0;
            if (gain>0) { return UiKit.value(gain,"%+.0f","pt")+"  "+duration; }
        }
        return "Power "+duration;
    }
    function ensureGraph() {
        if (graph!=null) { return; }
        var seconds=graphRange==0 ? 86400 : graphRange==1 ? 259200 : graphRange==2 ? 604800 : HistoryStore.RETAIN;
        var now=Time.now().value();
        var event=Config.read()["activity"] ? ActivityAnalyzer.latest(now) : null;
        markerTime=event==null ? null : event["at"];
        var cycle=HistoryStore.quickMetadata()["cycle"];
        if (cycle>now-seconds && cycle<=now) { seconds=now-cycle; }
        graph=new GraphData(now,seconds>0 ? seconds : 1); cursor=95;
    }
    function history(dc,inspect) {
        ensureGraph();
        var label=graphRange==0 ? "24H" : graphRange==1 ? "3D" : graphRange==2 ? "7D" : "15D";
        if (graph.fitted && graph.done && graph.count>0) {
            var span=graph.lastTime-graph.firstTime;
            label=span==0 ? "1 PT" : UiKit.spanBadge(span);
        }
        UiKit.header(dc,inspect ? "INSPECT" : "HISTORY",label);
        if (graph.memoryLimited && graph.count==0) { UiKit.info(dc,"Try again","Memory","Reopen History"); return; }
        if (graph.count==0) {
            UiKit.line(dc,88,graph.done ? "Collecting" : "Reading",UiKit.HERO);
            if (graph.done) { UiKit.line(dc,126,"No readings yet",UiKit.LABEL); }
            return;
        }
        var lo=100.0; var hi=0.0;
        for (var i=0;i<96;i+=1) {
            if (graph.populated(i) && graph.low(i)<lo) { lo=graph.low(i); }
            if (graph.populated(i) && graph.high(i)>hi) { hi=graph.high(i); }
        }
        var min=(lo/5).toNumber()*5-5; var max=(hi/5).toNumber()*5+5;
        if (min<0) { min=0; } if (max>100) { max=100; }
        if (hi-lo<5) {
            max=(hi+0.999).toNumber();
            if (max<5) { max=5; }
            min=max-5;
        }
        var top=UiKit.PLOT_TOP; var bottom=UiKit.PLOT_BOTTOM;
        UiKit.small(dc,17,top-11,max.toString()); UiKit.small(dc,17,bottom-11,min.toString());
        for (var tick=45;tick<143;tick+=6) {
            dc.drawLine(tick,top,tick+1,top);
            dc.drawLine(tick,bottom,tick+1,bottom);
        }
        var prev=-1; var prevY=0;
        for (var j=0;j<96;j+=1) {
            if (!graph.populated(j)) { continue; }
            var y1=UiKit.plotY(graph.high(j),min,max);
            var y2=UiKit.plotY(graph.low(j),min,max);
            var y=UiKit.plotY(graph.level(j),min,max);
            var x=47+j;
            if (prev>=0 && IntervalPolicy.observed(graph.at(prev),graph.at(j)) &&
                !graph.charging(j) && !graph.charging(prev) && !graph.hasBoundary(j) &&
                !graph.hasBoundary(prev) && graph.level(j)-graph.level(prev)<=1.0) {
                dc.drawLine(47+prev,prevY,x,y);
                dc.drawLine(47+prev,prevY+(prevY==bottom ? -1 : 1),x,y+(y==bottom ? -1 : 1));
            }
            dc.drawLine(x,y1,x,y2);
            if (y1==y2) { dc.fillRectangle(x,y==bottom ? y-1 : y,2,2); }
            if (graph.charging(j)) { dc.drawLine(x,bottom-3,x,bottom); }
            prev=j; prevY=y;
        }
        if (markerTime!=null && markerTime>=graph.fromTime && markerTime<=graph.toTime) {
            var ex=47+((markerTime-graph.fromTime)*95/(graph.toTime-graph.fromTime)).toNumber();
            dc.drawLine(ex,bottom,ex,bottom+3);
        }
        if (inspect) {
            var c=graph.nearest(cursor);
            if (c!=null) {
                var cx=47+(c).toNumber();
                dc.drawLine(cx,top,cx,bottom);
                UiKit.line(dc,121,UiKit.date(graph.at(c)),UiKit.LABEL);
                UiKit.line(dc,145,graph.level(c).format("%.1f")+"%",UiKit.LABEL);
            }
        } else {
            if (!graph.done || graph.memoryLimited) {
                UiKit.line(dc,132,graph.done ? "Partial history" : "Reading",UiKit.LABEL);
            } else if (graph.count==1) {
                UiKit.line(dc,121,UiKit.date(graph.firstTime),UiKit.LABEL);
                UiKit.line(dc,145,UiKit.value(graph.firstLevel,"%.1f","%"),UiKit.LABEL);
            } else {
                UiKit.row(dc,121,UiKit.endpoint(graph.firstTime,graph.fitted),UiKit.endpoint(graph.lastTime,graph.fitted));
                var net=graph.lastLevel-graph.firstLevel;
                var caption="Net "+UiKit.value(net,"%+.1f","pt");
                if (!UiKit.fits(dc,caption,UiKit.LABEL,92)) {
                    caption="Net "+UiKit.value(net,"%+.0f","pt");
                }
                UiKit.line(dc,145,caption,UiKit.LABEL);
            }
        }
    }
    function drain(dc) {
        UiKit.header(dc,"DRAIN","24H");
        var covered=model["covered24"];
        var net=model["recentNet"];
        var supported=model["rate24"]!=null || (covered>0 && net>=0.5);
        if (!supported) {
            UiKit.line(dc,69,"Collecting",UiKit.HERO);
            UiKit.line(dc,100,covered>=43200 ? "Need net loss" : "Need data",UiKit.LABEL);
            if (covered<=0) { return; }
        } else {
            UiKit.line(dc,63,UiKit.value(net,"%.1f","pt"),UiKit.HERO);
            UiKit.line(dc,94,covered>=86400 ? "24h drain" : "Observed drain",UiKit.LABEL);
        }
        if (covered>=86400) {
            if (model["acceleration"]!=null) {
                UiKit.metricRow(dc,122,"Rate",UiKit.value(model["acceleration"],"%+.0f","%"));
                UiKit.line(dc,147,"vs prior",UiKit.LABEL);
            } else if (!supported) { UiKit.line(dc,125,"24h covered",UiKit.VALUE); }
            return;
        }
        UiKit.line(dc,supported ? 117 : 123,UiKit.duration(covered)+" / 24h",UiKit.VALUE);
        var y=supported ? 142 : 149;
        dc.drawRectangle(33,y,110,6);
        var filled=UiKit.coveragePixels(covered,108);
        if (filled>0) { dc.fillRectangle(34,y+1,filled,4); }
        if (supported) { UiKit.line(dc,147,"Partial data",UiKit.LABEL); }
    }
    function forecast(dc) {
        var confidence=model["confidence"];
        var shortConfidence=confidence.equals("Good") ? "GOOD" :
            confidence.equals("Learning") ? "" : "LOW";
        UiKit.header(dc,"FORECAST",shortConfidence);
        var range="";
        if (model["rangeLowDays"]!=null && model["rangeHighDays"]!=null) {
            range=model["rangeLowDays"].toNumber()+"-"+(model["rangeHighDays"]+0.999).toNumber()+"d";
        } else if (model["etaDays"]!=null) { range=UiKit.estimate(model["etaDays"],confidence); }
        if (range.equals("") || confidence.equals("Learning")) { learningOverview(dc); return; }
        if (!UiKit.fits(dc,range,UiKit.HERO,132)) {
            range=UiKit.estimate(model["etaDays"],confidence);
        }
        UiKit.line(dc,63,range,UiKit.HERO);
        UiKit.line(dc,94,shortConfidence.equals("LOW") ? "Low confidence" : "Remaining",UiKit.LABEL);
        UiKit.metricRow(dc,118,"To "+model["target"]+"%",UiKit.estimate(model["thresholdDays"],confidence));
        if (model["nativeEtaDays"]!=null) {
            UiKit.metricRow(dc,144,"Garmin",model["nativeEtaDays"].format("%.0f")+"d");
        }
    }
    function drainDetail(dc) {
        UiKit.header(dc,"BY TIME","24H");
        var day=model["dayRate"]; var night=model["nightRate"];
        rateRow(dc,UiKit.CONTENT_TOP,"Day",day);
        rateRow(dc,108,"Night",night);
        var text=day==null || night==null ? "Limited data" :
            "Night "+UiKit.value(100.0*(night-day)/day,"%+.0f","%");
        UiKit.line(dc,136,text,UiKit.LABEL);
    }
    function rateRow(dc,y,label,rate) {
        UiKit.inBox(dc,y,label,UiKit.LABEL,20,74,Graphics.TEXT_JUSTIFY_LEFT);
        UiKit.inBox(dc,y,rate==null ? "N/A" : UiKit.value(rate,"%.2f","%/h"),
            UiKit.LABEL,76,154,Graphics.TEXT_JUSTIFY_RIGHT);
    }
    function activity(dc) {
        UiKit.header(dc,"ACTIVITY",batteryText());
        var e=model["lastActivity"];
        if (e==null) { UiKit.line(dc,88,"No marker",UiKit.VALUE); return; }
        UiKit.line(dc,63,UiKit.date(e["at"]),UiKit.VALUE);
        UiKit.row(dc,90,"SPORT",e["sport"].toString());
        UiKit.row(dc,116,"NEARBY",e["nearbyDrop"]==null ? "N/A" : UiKit.value(e["nearbyDrop"],"%.1f","pt"));
        UiKit.line(dc,142,"Near finish",UiKit.LABEL);
    }
    function scenario(dc) {
        UiKit.header(dc,"CHARGE",model["target"]+"%");
        var date=UiKit.chargeDate(model["chargeBy"]);
        if (date.equals("")) { UiKit.line(dc,68,"Learning",UiKit.VALUE); }
        else {
            UiKit.line(dc,65,date,UiKit.HERO);
            UiKit.line(dc,96,"Est. charge",UiKit.LABEL);
        }
        UiKit.row(dc,119,"Full",UiKit.estimate(model["fullDays"],model["confidence"]));
        UiKit.line(dc,144,"No split",UiKit.LABEL);
    }
    function insight(dc) {
        UiKit.header(dc,"INSIGHT",batteryText());
        var v=model["insight"];
        if (v==null) {
            UiKit.line(dc,82,model["etaDays"]==null || model["acceleration"]==null ? "Learning" : "No anomaly",UiKit.VALUE);
            return;
        }
        if (v==1) { UiKit.info(dc,"Charge soon",UiKit.estimate(model["thresholdDays"],model["confidence"]),null); }
        else if (v==2) { UiKit.info(dc,"Higher drain",UiKit.value(model["acceleration"],"%+.0f","%"),"vs prior day"); }
        else if (v==3) { UiKit.line(dc,82,model["estChange"]>0 ? "Drain rising" : "Drain easing",UiKit.VALUE); }
        else if (v==4) { UiKit.info(dc,"Near activity",UiKit.value(model["lastActivity"]["nearbyDrop"],"%.1f","pt"),"Near finish"); }
        else { UiKit.info(dc,"Night change",UiKit.value(model["nightChange"],"%+.0f","%"),"vs prior night"); }
    }
    function settingLabel(i) {
        if (i==0) { return "Sample"; } if (i==1) { return "Activity"; }
        if (i==2) { return "Gain"; } if (i==3) { return "Target"; }
        if (i==4) { return "Start"; } if (i==5) { return "End"; }
        if (i==6) { return "Erase"; } return i==7 ? "About" : "Data";
    }
    function settingLongLabel(i) {
        if (i==0) { return "SAMPLING"; } if (i==1) { return "ACTIVITY"; }
        if (i==2) { return "RESET GAIN"; } if (i==3) { return "CHARGE TARGET"; }
        if (i==4) { return "NIGHT START"; } if (i==5) { return "NIGHT END"; }
        return "SETTINGS";
    }
    function settingValue(i) {
        var c=Config.read();
        if (i==0) { return Config.interval(Time.now().value())+"m"; }
        if (i==1) { return c["activity"] ? "ON" : "OFF"; }
        if (i==2) { return c["charge"]+"pt"; } if (i==3) { return c["target"]+"%"; }
        if (i==4) { return c["nightStart"].format("%02d")+":00"; }
        if (i==5) { return c["nightEnd"].format("%02d")+":00"; }
        return "";
    }
    function drawSettings(dc) {
        if (screen.equals("data")) {
            if (meta==null) { meta=HistoryStore.quickMetadata(); }
            var now=Time.now().value();
            UiKit.header(dc,"DATA",Config.interval(now)+"m");
            UiKit.row(dc,77,"Last",meta["last"]>0 ? UiKit.spanBadge(now-meta["last"]) : "N/A");
            UiKit.row(dc,100,"BG",meta["bgLast"]>0 ? UiKit.spanBadge(now-meta["bgLast"]) : "N/A");
            UiKit.row(dc,123,"Saved",meta["bg"].toString());
            if (meta["cycle"]>0 && meta["cycle"]<=now) {
                UiKit.row(dc,146,"Age",UiKit.spanBadge(now-meta["cycle"]));
            }
            return;
        }
        UiKit.header(dc,screen.equals("about") ? "ABOUT" : "SETTINGS",null);
        if (screen.equals("about")) {
            UiKit.line(dc,74,"BatteryLab",UiKit.HERO);
            UiKit.line(dc,108,"v0.1",UiKit.VALUE);
            UiKit.line(dc,143,"OFFLINE  INSTINCT 2",UiKit.LABEL); return;
        }
        if (screen.equals("confirm")) {
            UiKit.info(dc,settingsIndex==0 ? "5M DIAGNOSTIC" : "RESET HISTORY",choice==0 ? "CANCEL" : "CONFIRM",settingsIndex==0 ? "ENDS AFTER 2H" : "ERASE OBSERVATIONS"); return;
        }
        if (screen.equals("setting")) {
            UiKit.info(dc,settingLongLabel(settingsIndex),settingValue(settingsIndex),"UP/DOWN: CHANGE"); return;
        }
        var top=settingsIndex-1; if (top<0) { top=0; } if (top>6) { top=6; }
        for (var i=top;i<top+3;i+=1) {
            var y=68+(i-top)*30;
            UiKit.row(dc,y,(i==settingsIndex ? ">" : "")+settingLabel(i),settingValue(i));
        }
    }
    function changeChoice(delta) {
        var c=Config.read(); var n;
        if (settingsIndex==0) {
            var current=Config.interval(Time.now().value());
            n=current==20 ? 0 : current==60 ? 1 : 2;
            n=(n+delta+3)%3;
            if (n==2) { screen="confirm"; choice=0; }
            else { Config.setMode(n==0 ? 20 : 60,Time.now().value()); }
        } else if (settingsIndex==1) { Config.setActivity(!c["activity"]); }
        else if (settingsIndex==2) { n=c["charge"]==3 ? 0 : c["charge"]==5 ? 1 : 2; n=(n+delta+3)%3; Config.setCharge(n==0 ? 3 : n==1 ? 5 : 10); }
        else if (settingsIndex==3) { n=c["target"]==10 ? 0 : c["target"]==20 ? 1 : 2; n=(n+delta+3)%3; Config.setTarget(n==0 ? 10 : n==1 ? 20 : 30); }
        else if (settingsIndex==4 || settingsIndex==5) {
            var start=c["nightStart"]; var end=c["nightEnd"];
            if (settingsIndex==4) { start=(start+delta+24)%24; } else { end=(end+delta+24)%24; }
            if (start!=end) { Config.setNight(start,end); }
        }
    }
    function manualReset() {
        var now=Time.now().value(); var stats=System.getSystemStats();
        if (stats==null || stats.battery==null || stats.battery<0 || stats.battery>100) { return; }
        Storage.setValue("reset1",{"v"=>1,"at"=>now,"level"=>(stats.battery*100+0.5).toNumber()});
        AnalyticsEngine.memo=null; graph=null;
    }
    function key(k) {
        // A pending slice belongs to the page that scheduled it. Drop the
        // callback before changing pages; the new page starts its own work.
        stopTimer();
        model=null; meta=null; retryAllowed=true;
        if (k==WatchUi.KEY_MENU) { screen="settings"; WatchUi.requestUpdate(); return true; }
        if (k==WatchUi.KEY_ESC) {
            if (screen.equals("main")) { return false; }
            if (screen.equals("setting") || screen.equals("confirm") || screen.equals("about") || screen.equals("data")) { screen="settings"; }
            else { screen="main"; }
            WatchUi.requestUpdate(); return true;
        }
        if (screen.equals("settings")) {
            if (k==WatchUi.KEY_UP && settingsIndex>0) { settingsIndex-=1; }
            else if (k==WatchUi.KEY_DOWN && settingsIndex<8) { settingsIndex+=1; }
            else if (k==WatchUi.KEY_ENTER) {
                if (settingsIndex==8) { screen="data"; }
                else if (settingsIndex==7) { screen="about"; }
                else if (settingsIndex==6) { screen="confirm"; choice=0; }
                else { screen="setting"; }
            }
        } else if (screen.equals("setting")) {
            if (k==WatchUi.KEY_UP) { changeChoice(-1); }
            else if (k==WatchUi.KEY_DOWN) { changeChoice(1); }
            else if (k==WatchUi.KEY_ENTER) { screen="settings"; }
        } else if (screen.equals("confirm")) {
            if (k==WatchUi.KEY_UP || k==WatchUi.KEY_DOWN) { choice=1-choice; }
            else if (k==WatchUi.KEY_ENTER) {
                if (choice==1) { if (settingsIndex==0) { Config.setMode(5,Time.now().value()); } else { manualReset(); } }
                screen="settings";
            }
        } else if (screen.equals("main")) {
            if (k==WatchUi.KEY_UP) { pageIndex=(pageIndex+3)%4; }
            else if (k==WatchUi.KEY_DOWN) { pageIndex=(pageIndex+1)%4; }
            else if (k==WatchUi.KEY_ENTER) {
                if (pageIndex==0) { screen="insight"; }
                else if (pageIndex==1) { screen="inspect"; ensureGraph(); }
                else if (pageIndex==2) { screen="drainDetail"; }
                else { screen="scenario"; }
            }
        } else if (screen.equals("inspect")) {
            if (k==WatchUi.KEY_UP || k==WatchUi.KEY_DOWN) {
                var direction=k==WatchUi.KEY_UP ? -1 : 1;
                var col=graph==null ? null : graph.nearest(cursor);
                if (col!=null) { cursor=graph.next(col,direction); }
                else { cursor+=direction; if (cursor<0) { cursor=0; } if (cursor>95) { cursor=95; } }
            }
            else if (k==WatchUi.KEY_ENTER) { graphRange=(graphRange+1)%4; graph=null; }
        } else if (screen.equals("drainDetail") && k==WatchUi.KEY_ENTER) { screen="activity"; }
        if (screen.equals("main") && pageIndex!=1) { graph=null; }
        if (screen.equals("main") && pageIndex<2) { AnalyticsEngine.release(); model=null; }
        WatchUi.requestUpdate(); return true;
    }
}

class MainInput extends WatchUi.BehaviorDelegate {
    var view;
    function initialize(v) { BehaviorDelegate.initialize(); view=v; }
    function onSelect() { return view.key(WatchUi.KEY_ENTER); }
    function onNextPage() { return view.key(WatchUi.KEY_DOWN); }
    function onPreviousPage() { return view.key(WatchUi.KEY_UP); }
    function onMenu() { return view.key(WatchUi.KEY_MENU); }
    function onBack() { return view.key(WatchUi.KEY_ESC); }
    function onKey(e) { return view.key(e.getKey()); }
}
