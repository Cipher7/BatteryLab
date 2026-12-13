import Toybox.Test;
import Toybox.Time;
import Toybox.Application.Storage;
import Toybox.Lang;
import Toybox.WatchUi;
import Toybox.Graphics;

(:test)
function uiSettingsPersistenceFixture(logger as Test.Logger) as Boolean {
    var original=Storage.getValue(Config.KEY);
    Test.assert(Config.setCharge(3)); Test.assertEqual(Config.read()["charge"],3);
    Test.assert(Config.setCharge(10)); Test.assertEqual(Config.read()["charge"],10);
    Test.assert(!Config.setCharge(4));
    Test.assert(Config.setTarget(30)); Test.assertEqual(Config.read()["target"],30);
    Test.assert(!Config.setNight(7,7));
    Test.assert(Config.setNight(22,6));
    Test.assertEqual(Config.read()["nightStart"],22);
    Test.assertEqual(Config.read()["nightEnd"],6);
    var now=Time.now().value();
    Test.assert(Config.setMode(20,now));
    Test.assert(Config.setMode(5,now));
    Test.assertEqual(Config.interval(now+1),5);
    Test.assertEqual(Config.interval(now+7200),20);
    if (original==null) { Storage.deleteValue(Config.KEY); } else { Storage.setValue(Config.KEY,original); }
    return true;
}

(:test)
function uiGraphBoundsFixture(logger as Test.Logger) as Boolean {
    var g=new GraphData(Time.now().value(),86400);
    Test.assert(g.nearest(0)==null);
    Test.assert(g.nearest(95)==null);
    g.add(g.fromTime,8500);
    g.add(g.toTime,7000);
    Test.assertEqual(g.nearest(-99),0);
    Test.assertEqual(g.nearest(999),95);
    Test.assertEqual(g.nearest(60),95);
    return true;
}

(:test)
function uiNavigationFixture(logger as Test.Logger) as Boolean {
    var v=new MainView();
    Test.assertEqual(v.pageIndex,0);
    v.key(WatchUi.KEY_DOWN); Test.assertEqual(v.pageIndex,1);
    v.key(WatchUi.KEY_ENTER); Test.assert(v.screen.equals("inspect"));
    v.key(WatchUi.KEY_UP); Test.assertEqual(v.cursor,94);
    v.key(WatchUi.KEY_ESC); Test.assert(v.screen.equals("main"));
    v.key(WatchUi.KEY_DOWN); Test.assertEqual(v.pageIndex,2);
    v.key(WatchUi.KEY_ENTER); Test.assert(v.screen.equals("drainDetail"));
    v.key(WatchUi.KEY_ENTER); Test.assert(v.screen.equals("activity"));
    v.key(WatchUi.KEY_ESC); Test.assert(v.screen.equals("main"));
    v.key(WatchUi.KEY_DOWN); Test.assertEqual(v.pageIndex,3);
    v.key(WatchUi.KEY_ENTER); Test.assert(v.screen.equals("scenario"));
    v.key(WatchUi.KEY_ESC); v.key(WatchUi.KEY_MENU);
    Test.assert(v.screen.equals("settings"));
    v.key(WatchUi.KEY_DOWN); Test.assertEqual(v.settingsIndex,1);
    v.key(WatchUi.KEY_ENTER); Test.assert(v.screen.equals("setting"));
    v.key(WatchUi.KEY_ESC); Test.assert(v.screen.equals("settings"));
    v.key(WatchUi.KEY_ESC); Test.assert(v.screen.equals("main"));
    return true;
}

(:test)
function uiTextFallbackFixture(logger as Test.Logger) as Boolean {
    Test.assertEqual(UiKit.days(null),"");
    Test.assertEqual(UiKit.age(null),"");
    Test.assertEqual(UiKit.age(90000),"1d 1h");
    Test.assertEqual("Good".toUpper(),"GOOD");
    Test.assertEqual(UiKit.value(1.25,"%+.1f","pt"),"+1.2pt");
    Test.assertEqual(UiKit.garminDays(28.0),"28d");
    Test.assertEqual(UiKit.garminDays(28.2),"28.2d");
    Test.assert(!UiKit.date(Time.now().value()).equals("--"));
    return true;
}

(:test)
function exclusiveOverviewStatesFixture(logger as Test.Logger) as Boolean {
    var v=new MainView();
    v.model={"connected"=>false,"etaDays"=>null};
    Test.assert(v.overviewState().equals("learning"));
    v.model={"connected"=>false,"etaDays"=>12.4};
    Test.assert(v.overviewState().equals("normal"));
    v.model={"connected"=>true,"etaDays"=>12.4};
    Test.assert(v.overviewState().equals("charging"));
    v.onHide();
    return true;
}

(:test)
function physicalLayoutBandsFixture(logger as Test.Logger) as Boolean {
    var hero=Graphics.getFontHeight(UiKit.HERO);
    var value=Graphics.getFontHeight(UiKit.VALUE);
    var label=Graphics.getFontHeight(UiKit.LABEL);
    logger.debug("Native heights hero="+hero+" value="+value+" label="+label);
    Test.assert(63+hero<=96);
    Test.assert(96+label<=122);
    Test.assert(122+value<=147);
    Test.assert(147+label<=170);
    Test.assert(122+value<=147);
    Test.assert(96+hero<=131);
    Test.assert(131+value<=170);
    Test.assert(96+label<=122 && 122+label<=147 && 147+label<=170);
    Test.assert(70<111 && 111<116 && 116+label<=141 && 141+label<=170);
    Test.assert(67+label<=93 && 93+label<=119 && 119+label<=145 && 145+label<=170);
    Test.assert(68+label<=98 && 98+label<=128 && 128+label<=170);
    Test.assert(1+label<=27 && 27+value<=62 && 28+label<=62);
    Test.assert(UiKit.bandRight(20,value)<=109);
    Test.assert(UiKit.bandLeft(147,label)>=30);
    Test.assert(UiKit.bandRight(147,label)<=146);
    Test.assert(!UiKit.intersects(16,63,144,hero,16,96,144,label));
    return true;
}

(:test)
function behaviorNavigationFixture(logger as Test.Logger) as Boolean {
    var v=new MainView();
    var delegate=new MainInput(v);
    Test.assert(delegate.onNextPage()); Test.assertEqual(v.pageIndex,1);
    Test.assert(delegate.onPreviousPage()); Test.assertEqual(v.pageIndex,0);
    Test.assert(delegate.onSelect()); Test.assert(v.screen.equals("insight"));
    Test.assert(delegate.onBack()); Test.assert(v.screen.equals("main"));
    Test.assert(delegate.onMenu()); Test.assert(v.screen.equals("settings"));
    return true;
}

(:test)
function summaryFirstStartupFixture(logger as Test.Logger) as Boolean {
    var original=Storage.getValue(HistoryStore.META);
    var summary=Storage.getValue(SummaryStore.KEY);
    Storage.deleteValue(HistoryStore.META);
    Storage.deleteValue(SummaryStore.KEY);
    var v=new MainView();
    v.meta=HistoryStore.quickMetadata();
    var m=v.lightModel();
    Test.assertEqual(v.meta["last"],0);
    Test.assert(m["etaDays"]==null);
    Test.assert(!AnalyticsEngine.isPending());
    v.onHide();
    if (original==null) { Storage.deleteValue(HistoryStore.META); }
    else { Storage.setValue(HistoryStore.META,original); }
    if (summary==null) { Storage.deleteValue(SummaryStore.KEY); }
    else { Storage.setValue(SummaryStore.KEY,summary); }
    return true;
}

(:test)
function malformedStartupMetadataFixture(logger as Test.Logger) as Boolean {
    var original=Storage.getValue(HistoryStore.META);
    Storage.setValue(HistoryStore.META,{"v"=>99,"last"=>"bad"});
    var v=new MainView();
    v.meta=HistoryStore.quickMetadata();
    Test.assertEqual(v.meta["v"],1);
    Test.assert(v.lightModel()["etaDays"]==null);
    Storage.setValue(HistoryStore.META,{"v"=>1,"rev"=>3,"last"=>0,"level"=>-1,
        "flags"=>0,"cycle"=>0,"start"=>-1,"connected"=>0,
        "sessionLevel"=>-1,"track"=>"bad","session"=>"bad"});
    v.meta=HistoryStore.quickMetadata();
    Test.assertEqual(v.meta["track"],0);
    Test.assertEqual(v.meta["session"],0);
    Test.assert(v.lightModel()["etaDays"]==null);
    v.onHide();
    if (original==null) { Storage.deleteValue(HistoryStore.META); }
    else { Storage.setValue(HistoryStore.META,original); }
    return true;
}

(:test)
function nativeDeviceFrameFixture(logger as Test.Logger) as Boolean {
    var canvas=new Graphics.BufferedBitmap({:width=>176,:height=>176,
        :palette=>[Graphics.COLOR_BLACK,Graphics.COLOR_WHITE]});
    var dc=canvas.getDc();
    var batteryWidth=dc.getTextWidthInPixels("BATTERY",UiKit.LABEL);
    var forecastWidth=dc.getTextWidthInPixels("FORECAST",UiKit.LABEL);
    logger.debug("Native header widths Battery="+batteryWidth+" Forecast="+forecastWidth);
    Test.assert(batteryWidth<=81);
    Test.assert(forecastWidth<=81 || dc.getTextWidthInPixels("OUTLOOK",UiKit.LABEL)<=81);
    Test.assert(20+forecastWidth<=113-12);
    Test.assert(129+dc.getFontHeight(UiKit.VALUE)<=170);
    Test.assert(dc.getTextWidthInPixels("Garmin",UiKit.LABEL)<=67);
    Test.assert(dc.getTextWidthInPixels("30d",UiKit.LABEL)<=46);
    Test.assert(108+dc.getFontHeight(UiKit.LABEL)<=134);
    var v=new MainView();
    var now=Time.now().value();
    for (var page=0;page<4;page+=1) {
        v.pageIndex=page;
        v.onUpdate(dc);
        v.stopTimer();
    }
    v.pageIndex=0;
    v.graph=null;
    v.meta=HistoryStore.quickMetadata();
    v.model={"nativeEtaDays"=>30.0,"connected"=>false,"etaDays"=>null};
    UiKit.clear(dc); v.overview(dc);
    v.model["nativeEtaDays"]=null;
    UiKit.clear(dc); v.overview(dc);
    v.model["connected"]=true;
    v.model["now"]=now; v.model["battery"]=100.0;
    UiKit.clear(dc); v.overview(dc);
    v.model["connected"]=false; v.model["etaDays"]=38.75; v.model["dailyDrain"]=2.58;
    v.model["cycleKnown"]=true; v.model["cycleStart"]=now-120600;
    UiKit.clear(dc); v.overview(dc);
    var g=new GraphData(now,86400);
    g.add(now-1800,9700); g.add(now-1200,9650); g.add(now,9650); g.done=true;
    v.graph=g;
    UiKit.clear(dc); v.history(dc,false);
    UiKit.clear(dc); v.history(dc,true);
    var accumulator=new AnalyticsAccumulator(now,now-3*86400,Config.read(),null);
    for (var i=0;i<=72;i+=1) { accumulator.add(now-(72-i)*3600,9800-i*22,0); }
    v.model=AnalyticsEngine.summarize(accumulator,82.0,30.0,20);
    UiKit.clear(dc); v.drain(dc);
    UiKit.clear(dc); v.drainDetail(dc);
    UiKit.clear(dc); v.activity(dc);
    UiKit.clear(dc); v.forecast(dc);
    UiKit.clear(dc); v.scenario(dc);
    UiKit.clear(dc); v.insight(dc);
    v.screen="settings";
    for (var j=0;j<8;j+=1) { v.settingsIndex=j; UiKit.clear(dc); v.drawSettings(dc); }
    v.onHide();
    var glance=new Graphics.BufferedBitmap({:width=>164,:height=>62,
        :palette=>[Graphics.COLOR_BLACK,Graphics.COLOR_WHITE]});
    (new BatteryGlance()).onUpdate(glance.getDc());
    return true;
}
