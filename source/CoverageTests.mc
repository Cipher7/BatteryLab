import Toybox.Lang;
import Toybox.Test;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.Application.Storage;
import Toybox.Graphics;

(:test)
function nineHourPartitionFixture(logger as Test.Logger) as Boolean {
    // Dec 13 02:45 through 12:35 on a synthetic same-day clock.
    var start=1797120000+2*3600+45*60;
    var now=start+35400;
    var a=new AnalyticsAccumulator(now,start,Config.read(),null);
    // 8h valid discharge at 0.1875 pt/h with alternating 15/25 min samples.
    var t=start;
    for (var i=0;i<=24;i+=1) {
        a.add(t,9500-((t-start)*150/28800),0);
        t+=(i%2==0 ? 900 : 1500);
    }
    a.add(start+30000,9630,5); // 20-minute entry boundary is observed, excluded from drain.
    a.add(start+32400,9870,1); // 40 minutes with two connected endpoints.
    a.add(start+34200,9960,4); // 30-minute departure boundary is observed, excluded.
    a.add(now,9960,0);        // Final 20 minutes are blocked by the edge flag.
    var m=AnalyticsEngine.summarize(a,100.0,30.0,20);
    Test.assertEqual(a.highWater-a.firstSample,35400);
    Test.assertEqual(a.observed24,35400);
    Test.assertEqual(a.charging24,2400);
    Test.assertEqual(m["covered24"],28800.0);
    Test.assertEqual(m["span24"],35400);
    Test.assertEqual(m["recentNet"],1.5);
    Test.assertEqual(m["sampleCount"],29);
    Test.assert(m["rate24"]==null && m["confidence"].equals("Provisional"));
    Test.assert(m["etaDays"]>22.1 && m["etaDays"]<22.4);
    var graph=new GraphData(now,86400);
    graph.add(start,9500); graph.add(now,9960);
    Test.assert(graph.lastLevel-graph.firstLevel>4.59 && graph.lastLevel-graph.firstLevel<4.61);
    Test.assertEqual(UiKit.duration(35400),"9h 50m");
    Test.assertEqual(UiKit.spanBadge(35400),"~10h");
    Test.assertEqual(UiKit.duration(108000),"1d 6h");
    return true;
}

(:test)
function coverageGapAndDuplicatesFixture(logger as Test.Logger) as Boolean {
    var now=1800000000;
    var a=new AnalyticsAccumulator(now,now-20000,Config.read(),null);
    a.add(now-18000,9900,0);
    a.add(now-18000,9900,0);
    a.add(now-3600,9700,0); // Four-hour gap excluded even though the endpoints exist.
    a.add(now-2400,9695,0);
    a.add(now-2700,9698,0); // Rollback and next boundary excluded.
    a.add(now-1200,9690,0);
    a.add(now,9680,0);
    Test.assertEqual(a.observed24,2400);
    Test.assertEqual(a.recent.seconds,2400.0);
    Test.assertEqual(a.sampleCount,5);
    var m=AnalyticsEngine.summarize(a,96.8,30.0,20);
    Test.assert(m["etaDays"]==null);
    return true;
}

(:test)
function detailNightWindowFixture(logger as Test.Logger) as Boolean {
    var end=1800000000;
    // Align to local hour and use a six-hour night. Old day readings
    // should not qualify the current Day row.
    var local=Gregorian.info(new Time.Moment(end),Time.FORMAT_SHORT);
    end-=local.min*60+local.sec;
    local=Gregorian.info(new Time.Moment(end-21600),Time.FORMAT_SHORT);
    var cfg=Config.read();
    cfg["nightStart"]=local.hour;
    cfg["nightEnd"]=(local.hour+6)%24;
    var a=new AnalyticsAccumulator(end,end-172800,cfg,null);
    for (var i=0;i<=8;i+=1) { a.add(end-144000+i*3600,9700-i*20,0); }
    for (var j=0;j<=6;j+=1) { a.add(end-21600+j*3600,9400-j*15,0); }
    var m=AnalyticsEngine.summarize(a,93.1,null,20);
    Test.assert(m["dayRate"]==null);
    Test.assert(m["nightRate"]>0.149 && m["nightRate"]<0.151);
    Test.assertEqual(m["covered24"],21600.0);
    return true;
}

(:test)
function rechargeSessionAcrossReopenFixture(logger as Test.Logger) as Boolean {
    HistoryStore.clear();
    Storage.deleteValue(HistoryStore.META);
    Storage.deleteValue(Config.KEY);
    var t=Time.now().value()-3900;
    Test.assert(CoreEngine.process(t,9400,true,2));
    Test.assert(CoreEngine.process(t+1200,9610,true,2));
    var reopened=HistoryStore.quickMetadata();
    Test.assertEqual(reopened["sessionLevel"],9400);
    Test.assert(CoreEngine.process(t+2400,9790,true,2));
    Test.assert(CoreEngine.process(t+3600,9900,false,2));
    var m=HistoryStore.quickMetadata();
    Test.assertEqual(m["cycle"],t+3600);
    Test.assertEqual(m["bgLast"],t+3600);
    Test.assertEqual(HistoryStore.count(t+3600),1);
    HistoryStore.clear();
    Storage.deleteValue(HistoryStore.META);
    return true;
}

(:test)
function plotAndTypographyFixture(logger as Test.Logger) as Boolean {
    var surface=new Graphics.BufferedBitmap({:width=>176,:height=>176,
        :palette=>[Graphics.COLOR_BLACK,Graphics.COLOR_WHITE]});
    var dc=surface.getDc();
    var h=dc.getFontHeight(Graphics.FONT_NUMBER_MEDIUM);
    logger.debug("Runtime numeric height="+h+" old hero="+dc.getFontHeight(UiKit.HERO));
    Test.assert(h>dc.getFontHeight(UiKit.HERO) && h<=53);
    Test.assertEqual(UiKit.plotY(100,85,100),UiKit.CONTENT_TOP);
    Test.assertEqual(UiKit.plotY(85,85,100),UiKit.PLOT_BOTTOM);
    Test.assertEqual(UiKit.plotY(92.5,85,100),93);
    Test.assert(dc.getTextWidthInPixels("0.15%/h",UiKit.LABEL)<=69);
    UiKit.clear(dc);
    var v=new MainView();
    v.model={"etaDays"=>22.0,"confidence"=>"Provisional","dailyDrain"=>4.5};
    v.normalOverview(dc);
    v.model["etaDays"]=5.0; v.normalOverview(dc);
    v.model["etaDays"]=121.0; v.normalOverview(dc);
    v.model={"dayRate"=>null,"nightRate"=>0.15};
    v.drainDetail(dc);
    v.model["dayRate"]=0.18; v.drainDetail(dc);
    v.screen="data"; v.drawSettings(dc);
    v.onHide();
    return true;
}

(:test)
function temporalRegistrationAndCommitFixture(logger as Test.Logger) as Boolean {
    HistoryStore.clear();
    ForegroundInbox.clear();
    Storage.deleteValue(HistoryStore.META);
    Storage.deleteValue(Config.KEY);
    CoreEngine.schedule();
    var registered=Toybox.Background.getTemporalEventRegisteredTime();
    Test.assert(registered instanceof Time.Duration && registered.value()==1200);
    // Call the same collector that the temporal service invokes. This
    // verifies the saved data path, independently of simulator scheduling.
    var before=Time.now().value();
    Test.assert(CoreEngine.observe(2));
    var meta=HistoryStore.quickMetadata();
    Test.assert(meta["bgLast"]>=before && meta["bgLast"]<=Time.now().value());
    Test.assertEqual(meta["last"],meta["bgLast"]);
    Test.assertEqual(meta["bg"],1);
    Test.assertEqual(HistoryStore.count(Time.now().value()),1);
    HistoryStore.clear();
    Storage.deleteValue(HistoryStore.META);
    return true;
}
