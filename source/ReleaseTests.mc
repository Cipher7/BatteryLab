import Toybox.Test;
import Toybox.Time;
import Toybox.Lang;
import Toybox.Application.Storage;

(:test)
function queuedResetSingleWriterFixture(logger as Test.Logger) as Boolean {
    HistoryStore.clear(); ForegroundInbox.clear();
    Storage.deleteValue(HistoryStore.META); Storage.deleteValue("reset1");
    var now=Time.now().value();
    Test.assert(CoreEngine.process(now-600,8000,false,2));
    Test.assertEqual(HistoryStore.count(now),1);
    Storage.setValue("reset1",{"v"=>1,"at"=>now,"level"=>8500});
    // The foreground request alone must not modify canonical history.
    Test.assertEqual(HistoryStore.count(now),1);
    Test.assert(CoreEngine.applyResetRequest(now));
    Test.assertEqual(HistoryStore.count(now),0);
    var m=HistoryStore.metadata();
    Test.assertEqual(m["cycle"],now);
    Test.assertEqual(m["start"],8500);
    Test.assert(Storage.getValue("reset1")==null);
    Test.assert(!CoreEngine.applyResetRequest(now));
    Storage.setValue("reset1",{"v"=>1,"at"=>now,"level"=>15000});
    Test.assert(!CoreEngine.applyResetRequest(now));
    Test.assert(Storage.getValue("reset1")==null);
    HistoryStore.clear(); ForegroundInbox.clear(); Storage.deleteValue(HistoryStore.META);
    return true;
}

(:test)
function boundedInboxDrainFixture(logger as Test.Logger) as Boolean {
    HistoryStore.clear(); ForegroundInbox.clear();
    Storage.deleteValue(HistoryStore.META);
    var now=Time.now().value();
    for (var i=0;i<10;i+=1) {
        Test.assert(ForegroundInbox.append(now-1800+i*180,8000-i*10,false));
    }
    ForegroundInbox.drain(now);
    var m=HistoryStore.metadata();
    Test.assertEqual(m["lastInbox"],now-1800+7*180);
    Test.assertEqual(ForegroundInbox.pending(m["lastInbox"],now),2);
    ForegroundInbox.drain(now);
    m=HistoryStore.metadata();
    Test.assertEqual(m["lastInbox"],now-1800+9*180);
    HistoryStore.clear(); ForegroundInbox.clear(); Storage.deleteValue(HistoryStore.META);
    return true;
}
