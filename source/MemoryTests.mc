import Toybox.Lang;
import Toybox.Test;
import Toybox.System;
import Toybox.Time;
import Toybox.Application.Storage;

(:test)
function packedChunkReadFixture(logger as Test.Logger) as Boolean {
    var now=Time.now().value();
    var day=now/86400;
    var key=HistoryStore.key(day%HistoryStore.SLOTS);
    var original=Storage.getValue(key);
    var data=new [0]b;
    for (var i=0;i<128;i+=1) { SampleCodec.put(data,day*86400+i*300,9500-i,0); }
    Storage.setValue(key,{"v"=>1,"day"=>day,"data"=>data});
    var before=System.getSystemStats().usedMemory;
    var legacy=Storage.getValue(key);
    var legacyDelta=System.getSystemStats().usedMemory-before;
    Test.assertEqual(legacy["data"].size(),896);
    legacy=null;
    Storage.setValue(key,data);
    before=System.getSystemStats().usedMemory;
    var packed=Storage.getValue(key);
    var packedDelta=System.getSystemStats().usedMemory-before;
    Test.assertEqual(packed.size(),896);
    logger.debug("128-record getValue retained bytes: legacy="+legacyDelta+" packed="+packedDelta);
    if (original==null) { Storage.deleteValue(key); } else { Storage.setValue(key,original); }
    return true;
}


(:test)
function packedUpgradeAndRetentionFixture(logger as Test.Logger) as Boolean {
    HistoryStore.clear();
    Storage.deleteValue(HistoryStore.META);
    var now=Time.now().value();
    var t=(now/86400)*86400+3600;
    var day=t/86400;
    var oldestDay=day-15;
    var edge=new [0]b;
    SampleCodec.put(edge,oldestDay*86400+1200,9900,0);
    SampleCodec.put(edge,oldestDay*86400+4800,9880,0);
    Storage.setValue(HistoryStore.key(oldestDay%17),{"v"=>1,"day"=>oldestDay,"data"=>edge});
    var legacy=new [0]b;
    SampleCodec.put(legacy,t-1200,9400,0);
    Storage.setValue(HistoryStore.key(day%17),{"v"=>1,"day"=>day,"data"=>legacy});
    var meta=HistoryStore.quickMetadata();
    Test.assert(HistoryStore.append(t,9390,0,meta));
    var upgraded=Storage.getValue(HistoryStore.key(day%17));
    Test.assert(upgraded instanceof ByteArray);
    Test.assertEqual(upgraded.size(),14);
    Test.assertEqual(SampleCodec.time(upgraded,0),t-1200);
    Test.assertEqual(HistoryReader.dayData(oldestDay).size(),7);
    Test.assertEqual(HistoryStore.count(t),3);
    HistoryStore.clear();
    Storage.deleteValue(HistoryStore.META);
    return true;
}
