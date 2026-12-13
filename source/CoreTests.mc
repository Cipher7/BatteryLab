import Toybox.Application.Storage;
import Toybox.Lang;
import Toybox.Test;
import Toybox.Time;
import Toybox.System;

(:test)
function codecRoundTrip(logger as Test.Logger) as Boolean {
    var b = new [0]b;
    Test.assert(SampleCodec.put(b, 1800000000, 6850, 7));
    Test.assertEqual(b.size(), 7);
    Test.assertEqual(SampleCodec.time(b,0), 1800000000);
    Test.assertEqual(SampleCodec.level(b,0), 6850);
    Test.assertEqual(b[6], 7);
    Test.assert(!SampleCodec.put(b, 1800000001, 10001, 0));
    Test.assert(!SampleCodec.good(b,1));
    return true;
}

(:test)
function retentionAndDedup(logger as Test.Logger) as Boolean {
    HistoryStore.clear();
    Storage.deleteValue(HistoryStore.META);
    var m = HistoryStore.metadata();
    var t = 1800000000;
    Test.assert(HistoryStore.append(t, 8000, 0, m));
    Test.assert(!HistoryStore.append(t+30, 8000, 0, m));
    Test.assert(HistoryStore.append(t+180, 7900, 0, m));
    Test.assertEqual(HistoryStore.count(t+180), 2);
    Test.assertEqual(HistoryStore.count(t+HistoryStore.RETAIN+181), 0);
    HistoryStore.clear();
    Storage.deleteValue(HistoryStore.META);
    return true;
}

(:test)
function diagnosticExpiry(logger as Test.Logger) as Boolean {
    Storage.deleteValue(Config.KEY);
    var t = 1800000000;
    Test.assert(Config.setMode(60,t));
    Test.assert(Config.setMode(5,t));
    Test.assertEqual(Config.interval(t+7199),5);
    Test.assertEqual(Config.interval(t+7200),60);
    Test.assert(Config.reconcile(t+7201));
    Test.assertEqual(Config.interval(t+7201),60);
    Storage.deleteValue(Config.KEY);
    return true;
}

(:test)
function learningStates(logger as Test.Logger) as Boolean {
    var m = HistoryStore.metadata();
    m["connected"] = 1;
    Test.assertEqual(CoreEngine.state(m),"CONNECTED");
    m["connected"] = 0;
    m["track"] = 1800000000;
    m["last"] = 1800021599;
    m["start"] = 8000;
    m["level"] = 7900;
    Test.assertEqual(CoreEngine.state(m),"LEARNING");
    m["last"] = 1800021600;
    Test.assertEqual(CoreEngine.state(m),"NORMAL");
    return true;
}

(:test)
function chargeBoundaries(logger as Test.Logger) as Boolean {
    Test.assert(!ChargeLogic.meaningful(5000,5499,5));
    Test.assert(ChargeLogic.meaningful(5000,5500,5));
    Test.assert(!ChargeLogic.meaningful(-1,5500,5));
    Test.assert(!ChargeLogic.probable(5000,5500,3599));
    Test.assert(ChargeLogic.probable(5000,5500,3600));
    return true;
}

(:test)
function corruptedChunkRecovery(logger as Test.Logger) as Boolean {
    HistoryStore.clear();
    Storage.deleteValue(HistoryStore.META);
    var t = 1800000000;
    var data = new [0]b;
    SampleCodec.put(data,t,8000,0);
    SampleCodec.put(data,t+300,7900,0);
    data[11] = 255;
    data[12] = 255;
    data.add(23); // Interrupted trailing byte must not erase the valid prefix.
    var day = (t/86400).toNumber();
    Storage.setValue(HistoryStore.key(HistoryStore.slot(t)),{"v"=>1,"day"=>day,"data"=>data});
    var c = HistoryStore.chunk(HistoryStore.slot(t),day);
    Test.assertEqual(c["data"].size(),7);
    Test.assertEqual(HistoryStore.count(t),1);
    HistoryStore.clear();
    Storage.deleteValue(HistoryStore.META);
    return true;
}

(:test)
function hardRecordCap(logger as Test.Logger) as Boolean {
    HistoryStore.clear();
    Storage.deleteValue(HistoryStore.META);
    var t = 1800000000;
    var data = new [0]b;
    for (var i = 0; i < HistoryStore.LIMIT; i += 1) {
        SampleCodec.put(data,t+i*300,8000-i,4);
    }
    var day = (t/86400).toNumber();
    Storage.setValue(HistoryStore.key(HistoryStore.slot(t)),{"v"=>1,"day"=>day,"data"=>data});
    var m = HistoryStore.metadata();
    Test.assert(HistoryStore.append(t+HistoryStore.LIMIT*300,7800,4,m));
    var c = HistoryStore.chunk(HistoryStore.slot(t),day);
    Test.assertEqual(c["data"].size(),HistoryStore.LIMIT*7);
    Test.assertEqual(SampleCodec.time(c["data"],c["data"].size()-7),t+HistoryStore.LIMIT*300);
    HistoryStore.clear();
    Storage.deleteValue(HistoryStore.META);
    return true;
}

(:test)
function interruptedMetadataRecovery(logger as Test.Logger) as Boolean {
    HistoryStore.clear();
    Storage.deleteValue(HistoryStore.META);
    var t = Time.now().value();
    var data = new [0]b;
    SampleCodec.put(data,t,7200,0);
    var day = (t/86400).toNumber();
    Storage.setValue(HistoryStore.key(HistoryStore.slot(t)),{"v"=>1,"day"=>day,"data"=>data});
    var m = HistoryStore.metadata();
    Test.assertEqual(m["last"],t);
    Test.assertEqual(m["level"],7200);
    Test.assertEqual(m["recovered"],1);
    HistoryStore.clear();
    Storage.deleteValue(HistoryStore.META);
    return true;
}

(:test)
function simulatorMemorySnapshot(logger as Test.Logger) as Boolean {
    var s = System.getSystemStats();
    logger.debug("Simulator memory used=" + s.usedMemory + " free=" + s.freeMemory + " total=" + s.totalMemory);
    Test.assert(s.totalMemory > s.usedMemory);
    return true;
}

(:test)
function chargeCycleIntegration(logger as Test.Logger) as Boolean {
    HistoryStore.clear();
    Storage.deleteValue(HistoryStore.META);
    Storage.deleteValue(Config.KEY);
    var t = 1800000000;
    Test.assert(CoreEngine.process(t,5000,false,1));
    Test.assert(CoreEngine.process(t+300,5000,true,2));
    Test.assert(CoreEngine.process(t+3600,5400,true,2));
    Test.assert(CoreEngine.process(t+3900,5400,false,2));
    Test.assertEqual(HistoryStore.metadata()["cycle"],0);
    Test.assertEqual(HistoryStore.count(t+3900),4);
    Test.assert(CoreEngine.process(t+4200,5400,true,2));
    Test.assert(CoreEngine.process(t+7800,6100,true,2));
    Test.assert(CoreEngine.process(t+8100,6100,false,2));
    var m = HistoryStore.metadata();
    Test.assertEqual(m["cycle"],t+8100);
    Test.assertEqual(m["start"],6100);
    Test.assertEqual(HistoryStore.count(t+8100),1);
    HistoryStore.clear();
    Storage.deleteValue(HistoryStore.META);
    return true;
}

(:test)
function foregroundInboxMerge(logger as Test.Logger) as Boolean {
    HistoryStore.clear();
    Storage.deleteValue(HistoryStore.META);
    var now = Time.now().value();
    var t = now-600;
    Storage.deleteValue(ForegroundInbox.key(HistoryStore.slot(t)));
    Storage.deleteValue(ForegroundInbox.key(HistoryStore.slot(now)));
    Test.assert(ForegroundInbox.append(t,7000,false));
    Test.assert(!ForegroundInbox.append(t+30,7000,false));
    Test.assert(ForegroundInbox.append(t+300,6900,false));
    Test.assertEqual(ForegroundInbox.pending(0,now),2);
    ForegroundInbox.drain(now);
    Test.assertEqual(HistoryStore.count(now),2);
    Test.assertEqual(ForegroundInbox.pending(HistoryStore.metadata()["lastInbox"],now),0);
    HistoryStore.clear();
    Storage.deleteValue(HistoryStore.META);
    Storage.deleteValue(ForegroundInbox.key(HistoryStore.slot(t)));
    Storage.deleteValue(ForegroundInbox.key(HistoryStore.slot(now)));
    return true;
}
