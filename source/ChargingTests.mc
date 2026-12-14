import Toybox.Application.Storage;
import Toybox.Lang;
import Toybox.Test;
import Toybox.Time;
import Toybox.Time.Gregorian;

(:testSupport)
function chargeTestReset() {
    HistoryStore.clear();
    Storage.deleteValue(HistoryStore.META);
    Storage.deleteValue(Config.KEY);
}
(:testSupport)
function chargeTestGain(now) {
    return ChargeLogic.today(HistoryStore.quickMetadata(),now);
}

(:test)
function observedChargingAcrossCycles(logger as Test.Logger) as Boolean {
    chargeTestReset();
    var start=Time.today().value()+3600;
    Test.assert(chargeTestGain(start)==null);
    CoreEngine.process(start,4000,true,2);
    CoreEngine.process(start+1200,7000,true,2);
    CoreEngine.process(start+2400,6900,true,2);
    CoreEngine.process(start+3600,7000,true,2);
    Test.assert(!CoreEngine.process(start+3600,7000,true,2));
    CoreEngine.process(start+4800,7100,false,2);
    var first=HistoryStore.quickMetadata();
    Test.assertEqual(start,first["session"]);
    Test.assertEqual(start+4800,first["cycle"]);
    CoreEngine.process(start+6000,1000,false,2);
    CoreEngine.process(start+7200,1000,true,4);
    CoreEngine.process(start+8400,9900,true,2);
    CoreEngine.process(start+9600,9900,false,2);
    Test.assertEqual(start+7200,HistoryStore.quickMetadata()["session"]);
    Test.assertEqual(11900,chargeTestGain(start+9600));
    chargeTestReset();
    return true;
}

(:test)
function chargingUnknownCoverageAndMidnight(logger as Test.Logger) as Boolean {
    chargeTestReset();
    var midnight=Time.today().value();
    CoreEngine.process(midnight-1800,4000,false,2);
    CoreEngine.process(midnight-600,5000,true,2);
    CoreEngine.process(midnight+600,6000,true,2);
    Test.assert(chargeTestGain(midnight+600)==null);
    CoreEngine.process(midnight+1800,6500,true,2);
    Test.assertEqual(500,chargeTestGain(midnight+1800));
    CoreEngine.process(midnight+9001,6600,true,2);
    CoreEngine.process(midnight+10600,6700,false,2);
    CoreEngine.process(midnight+14200,8000,false,2);
    Test.assertEqual(500,chargeTestGain(midnight+14200));
    Test.assertEqual(midnight-600,HistoryStore.quickMetadata()["session"]);
    Test.assert(chargeTestGain(midnight+3*86400)==null);
    chargeTestReset();
    CoreEngine.process(midnight-600,4500,false,2);
    CoreEngine.process(midnight+600,4500,false,2);
    Test.assertEqual(0,chargeTestGain(midnight+600));
    Test.assert(chargeTestGain(midnight+12600)==null);
    chargeTestReset();
    return true;
}

(:test)
function chargingMetadataMigrationAndRecovery(logger as Test.Logger) as Boolean {
    chargeTestReset();
    var now=Time.now().value();
    var start=now-2400;
    CoreEngine.process(start,6500,true,2);
    var m=HistoryStore.quickMetadata();
    m.remove("chargingDay"); // Phase 10 metadata has the session but no daily tally.
    Storage.setValue(HistoryStore.META,m);
    Test.assert(chargeTestGain(start)==null);
    CoreEngine.process(start+600,6600,true,2);
    CoreEngine.process(start+1200,6700,true,2);
    Test.assertEqual(start,HistoryStore.quickMetadata()["session"]);
    Test.assertEqual(100,chargeTestGain(start+1200));

    // Simulate a durable history write with an interrupted metadata commit.
    m=HistoryStore.quickMetadata();
    var interrupted=start+1800;
    var slot=HistoryStore.slot(interrupted);
    var data=HistoryStore.chunkBytes(slot,interrupted/86400);
    SampleCodec.put(data,interrupted,6800,1);
    Storage.setValue(HistoryStore.key(slot),data);
    CoreEngine.process(now,6900,true,2);
    Test.assertEqual(100,chargeTestGain(now));
    Test.assertEqual(start,HistoryStore.quickMetadata()["session"]);

    m=HistoryStore.quickMetadata();
    m["chargingDay"][1]+=3600;
    Storage.setValue(HistoryStore.META,m);
    Test.assert(chargeTestGain(now)==null);
    m["chargingDay"]="bad";
    Storage.setValue(HistoryStore.META,m);
    Test.assert(chargeTestGain(now)==null);
    Test.assert(!CoreEngine.process(-1,0,true,2));
    chargeTestReset();
    return true;
}

(:testSupport)
function runSeededChargingSequences(seed) {
    var start=Time.today().value()+3600;
    var zone=Toybox.System.getClockTime().timeZoneOffset;
    var day=ChargeLogic.localDay(start);
    for (var run=0;run<256;run+=1) {
        seed=(seed*25173+13849)%65536;
        var base=2000+seed%3500;
        var gain=500+seed%1600;
        var m={"last"=>start,"flags"=>0};
        var at=start;
        // Eight samples: entry, rise, dip, equal peak, new peak, unplug,
        // unplugged (solar-like) gain, and entry for a second session.
        var levels=[base,base+gain,base+gain-200,base+gain,base+gain+300,
            base+gain+400,base+gain+1200,base+gain+900];
        for (var i=0;i<levels.size();i+=1) {
            at+=300+seed%1200;
            ChargeLogic.record(m,at,levels[i],i<5 || i==7,i>0 && i<=5);
            m["last"]=at;
        }
        Test.assertEqual(gain+300,m["chargingDay"][2]);
        Test.assertEqual(day,m["chargingDay"][0]);
        Test.assertEqual(zone,m["chargingDay"][1]);
    }
    return true;
}

(:test)
function seededChargingHighWaterFixture(logger as Test.Logger) as Boolean { return runSeededChargingSequences(139); }
(:test)
function seededChargingBatch2(logger as Test.Logger) as Boolean { return runSeededChargingSequences(1711); }
(:test)
function seededChargingBatch3(logger as Test.Logger) as Boolean { return runSeededChargingSequences(4027); }
(:test)
function seededChargingBatch4(logger as Test.Logger) as Boolean { return runSeededChargingSequences(10061); }
(:test)
function seededChargingBatch5(logger as Test.Logger) as Boolean { return runSeededChargingSequences(21191); }
(:test)
function seededChargingBatch6(logger as Test.Logger) as Boolean { return runSeededChargingSequences(28183); }
(:test)
function seededChargingBatch7(logger as Test.Logger) as Boolean { return runSeededChargingSequences(42839); }
(:test)
function seededChargingBatch8(logger as Test.Logger) as Boolean { return runSeededChargingSequences(52919); }

(:test)
function sixteenDayCollectionFixture(logger as Test.Logger) as Boolean {
    chargeTestReset();
    var end=Time.now().value()-600;
    var start=end-16*86400;
    for (var i=0;i<=1152;i+=1) {
        var at=start+i*1200;
        var level=9600-(i%72)*2;
        Test.assert(CoreEngine.process(at,level,false,2));
        if (i==72 || i==216 || i==504 || i==1080) {
            Test.assert(ActivityEvents.record(at+300,1,0));
            Test.assert(CoreEngine.process(at+300,level,false,3));
        } else if (i>=245 && i<251) {
            for (var extra=300;extra<1200;extra+=300) {
                Test.assert(CoreEngine.process(at+extra,level,false,2));
            }
        }
    }
    var retained=HistoryStore.count(end);
    Test.assert(retained>=1102 && retained<=1103);
    var m=HistoryStore.quickMetadata();
    Test.assertEqual(1171,m["bg"]);
    Test.assertEqual(4,Storage.getValue("events1").size());
    Test.assertEqual(end,m["last"]);
    Test.assertEqual(0,m["session"]);
    Test.assertEqual(0,chargeTestGain(end));
    chargeTestReset();
    return true;
}

(:test)
function readableOverviewGeometryFixture(logger as Test.Logger) as Boolean {
    var dc=new Toybox.Graphics.BufferedBitmap({:width=>176,:height=>176,
        :palette=>[Toybox.Graphics.COLOR_BLACK,Toybox.Graphics.COLOR_WHITE]}).getDc();
    UiKit.clear(dc);
    Test.assertEqual(31,dc.getFontHeight(UiKit.HERO));
    Test.assertEqual(24,dc.getFontHeight(UiKit.VALUE));
    Test.assertEqual(23,dc.getFontHeight(UiKit.LABEL));
    Test.assert(UiKit.inBox(dc,43,"Provisional",UiKit.LABEL,24,109,Toybox.Graphics.TEXT_JUSTIFY_LEFT));
    var estimates=["~27d","~9h","121d","30d"];
    for (var i=0;i<estimates.size();i+=1) { Test.assert(UiKit.line(dc,66,estimates[i],UiKit.HERO)); }
    Test.assert(UiKit.metricRow(dc,97,"Drain","5.4%/day"));
    Test.assert(UiKit.metricRow(dc,121,"Plugged","~6d 11h"));
    Test.assert(UiKit.metricRow(dc,145,"Today","0pt"));
    Test.assert(UiKit.metricRow(dc,145,"Today","119pt") ||
        UiKit.line(dc,145,"Day +119pt",UiKit.LABEL));
    Test.assert(UiKit.metricRow(dc,122,"Rate","+15%"));
    Test.assert(UiKit.fits(dc,"BY TIME",UiKit.LABEL,81));
    Test.assert(UiKit.metricRow(dc,145,"Today","N/A"));
    Test.assert(UiKit.line(dc,117,"12h 26m / 24h",UiKit.VALUE));
    return true;
}

(:test)
function drainCoverageBarFixture(logger as Test.Logger) as Boolean {
    Test.assertEqual(0,UiKit.coveragePixels(0,108));
    Test.assertEqual(0,UiKit.coveragePixels(-120,108));
    Test.assertEqual(54,UiKit.coveragePixels(43200,108));
    Test.assertEqual(55,UiKit.coveragePixels(44760,108));
    Test.assertEqual(108,UiKit.coveragePixels(86400,108));
    Test.assertEqual(108,UiKit.coveragePixels(90000,108));
    return true;
}

(:test)
function fourHourBinBoundaryRegression(logger as Test.Logger) as Boolean {
    var now=Time.now().value();
    var from=now-86400;
    var acc=new AnalyticsAccumulator(now,from,Config.read(),null);
    acc.add(from+2*3600,9000,0);
    acc.add(from+3*3600,8980,0);
    acc.add(from+5*3600,8940,0);
    acc.add(from+6*3600,8920,0);
    Test.assert(acc.binRate(0,0.5,0.2)>0.199 && acc.binRate(0,0.5,0.2)<0.201);
    Test.assert(acc.binRate(1,0.5,0.2)>0.199 && acc.binRate(1,0.5,0.2)<0.201);
    Test.assert(acc.binRate(2,0.5,0.2)==null);
    return true;
}

(:test)
function foregroundViewLifecycleFixture(logger as Test.Logger) as Boolean {
    chargeTestReset();
    var now=Time.now().value();
    var dc=new Toybox.Graphics.BufferedBitmap({:width=>176,:height=>176,
        :palette=>[Toybox.Graphics.COLOR_BLACK,Toybox.Graphics.COLOR_WHITE]}).getDc();
    for (var i=0;i<50;i+=1) {
        var view=new MainView();
        view.onUpdate(dc);
        view.key(Toybox.WatchUi.KEY_DOWN);
        view.key(Toybox.WatchUi.KEY_ENTER);
        Test.assertEqual("inspect",view.screen);
        var range=view.graphRange;
        view.key(Toybox.WatchUi.KEY_UP);
        view.key(Toybox.WatchUi.KEY_ENTER);
        Test.assertEqual((range+1)%4,view.graphRange);
        view.key(Toybox.WatchUi.KEY_ESC);
        view.key(Toybox.WatchUi.KEY_MENU);
        view.onUpdate(dc);
        Test.assertEqual("settings",view.screen);
        view.key(Toybox.WatchUi.KEY_ESC);
        view.onUpdate(dc);
        view.onHide();
        Test.assert(view.timer==null && view.graph==null && view.meta==null && view.model==null);
        Test.assert(!AnalyticsEngine.isPending());
    }
    logger.debug("50 view instances drew, navigated and released all page state");
    return true;
}

(:test)
function uncommittedConnectionStatusFixture(logger as Test.Logger) as Boolean {
    var view=new MainView();
    var now=Time.now().value();
    view.meta={"connected"=>0,"session"=>now-7200,"sessionLevel"=>-1};
    view.model={"now"=>now,"battery"=>50.0,"connected"=>true};
    Test.assertEqual("Power on",view.chargingStatus());
    view.meta["connected"]=1;
    view.meta["sessionLevel"]=4000;
    Test.assertEqual("+10pt  2h",view.chargingStatus());
    view.meta["session"]=now+60;
    Test.assertEqual("Power on",view.chargingStatus());
    view.onHide();
    return true;
}
