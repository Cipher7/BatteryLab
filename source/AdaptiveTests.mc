import Toybox.Lang;
import Toybox.Test;
import Toybox.Time;
import Toybox.Application.Storage;

(:test)
function adaptiveKnownRatesFixture(logger as Test.Logger) as Boolean {
    var now=1800000000;
    var levels=[3,5,10];
    for (var r=0;r<levels.size();r+=1) {
        var a=new AnalyticsAccumulator(now,now-3*86400,Config.read(),null);
        for (var h=0;h<=72;h+=1) {
            var offset=h*3600-(h%3)*120;
            a.add(now-3*86400+offset,9700-(offset*levels[r]*100/86400),0);
        }
        var m=AnalyticsEngine.summarize(a,75.0,30.0,20);
        Test.assert(m["dailyDrain"]>levels[r]-0.02 && m["dailyDrain"]<levels[r]+0.02);
        Test.assert(m["etaDays"]>75.0/levels[r]-0.1 && m["etaDays"]<75.0/levels[r]+0.1);
    }
    return true;
}

(:test)
function screenshotCycleAndReadinessFixture(logger as Test.Logger) as Boolean {
    var now=1800000000;
    var start=now-1800;
    var a=new AnalyticsAccumulator(now,start,Config.read(),null);
    a.add(start-1200,9300,0);
    a.add(start-600,9900,1);
    a.add(start,9970,0);
    a.add(now,9950,0);
    var m=AnalyticsEngine.summarize(a,100.0,30.0,20);
    Test.assertEqual(m["sampleCount"],2);
    Test.assertEqual(m["confidence"],"Learning");
    Test.assert(m["etaDays"]==null && m["fullDays"]==null && m["rate24"]==null);
    Test.assertEqual(m["nativeEtaDays"],30.0);
    var early=new AnalyticsAccumulator(now,now-21600,Config.read(),null);
    for (var i=0;i<=6;i+=1) { early.add(now-21600+i*3600,10000-i*15,0); }
    var p=AnalyticsEngine.summarize(early,99.1,30.0,20);
    Test.assertEqual(p["confidence"],"Provisional");
    Test.assert(p["etaDays"]!=null && p["rate24"]==null && p["rangeLowDays"]==null);
    Test.assertEqual(p["covered24"],21600.0);
    return true;
}

(:test)
function cacheCycleAndLiveLevelFixture(logger as Test.Logger) as Boolean {
    var now=1800000000;
    var meta={"rev"=>2,"cycle"=>now-36000,"last"=>now};
    var token=SummaryStore.token(meta,3);
    SummaryStore.writeModel(token,now,{"dataAt"=>now,"dailyDrain"=>5.0,"confidence"=>"Limited"});
    var c=SummaryStore.read(token,now);
    Test.assertEqual(SummaryStore.eta(c,80.0),16.0);
    Test.assertEqual(SummaryStore.eta(c,75.0),15.0);
    meta["cycle"]=now;
    Test.assert(SummaryStore.read(SummaryStore.token(meta,3),now)==null);
    Test.assert(SummaryStore.read(token,now+7201)==null);
    Storage.deleteValue(SummaryStore.KEY);
    return true;
}

(:test)
function forecastCheckpointFixture(logger as Test.Logger) as Boolean {
    var at=1800000000;
    var now=at+25200;
    var a=new AnalyticsAccumulator(now,at,Config.read(),null);
    a.checkpoint=[1,at,at,9000,4.8,0,0.0,0.0,0];
    for (var i=0;i<=7;i+=1) { a.add(at+i*3600,9000-i*20,0); }
    Test.assert(a.error!=null && a.error<0.001 && a.error>-0.001);
    var b=new AnalyticsAccumulator(now,at,Config.read(),null);
    b.checkpoint=a.checkpoint;
    for (var j=0;j<=7;j+=1) { b.add(at+j*3600,9000-j*25,j==2 ? 1 : 0); }
    Test.assert(b.error==null);
    AnalyticsEngine.saveCheckpoint(a,{"cycle"=>at,"last"=>now,"level"=>8860,"flags"=>0},4.8);
    var c=AnalyticsEngine.readCheckpoint(at,now,at);
    Test.assert(c!=null && c[5]==1);
    Test.assert(AnalyticsEngine.readCheckpoint(now,now,at)==null);
    Storage.deleteValue("eval9");
    return true;
}

(:test)
function rollingOriginFixture(logger as Test.Logger) as Boolean {
    // One origin per six hours, next 24h held out. Rates are known by construction.
    var start=1800000000;
    var schedule=[4,4,4,9,9,9,4,4,4];
    var levels=new [217];
    levels[0]=10000;
    for (var h=1;h<=216;h+=1) { levels[h]=levels[h-1]-schedule[(h-1)/24]*100/24.0; }
    var oldAbs=0.0; var newAbs=0.0; var oldBias=0.0; var newBias=0.0; var n=0; var oldWins=0;
    for (var origin=48;origin<=192;origin+=6) {
        var now=start+origin*3600;
        var a=new AnalyticsAccumulator(now,start,Config.read(),null);
        for (var j=0;j<=origin;j+=1) { a.add(start+j*3600,levels[j].toNumber(),0); }
        var m=AnalyticsEngine.summarize(a,levels[origin]/100.0,null,20);
        var old=(0.30*a.recent.rate(0.5,0.5)+0.45*a.three.rate(0.4,1.0)+0.25*a.retained.rate(0.35,0.5))*24.0;
        var actual=(levels[origin]-levels[origin+24])/100.0;
        var eOld=actual-old; var eNew=actual-m["dailyDrain"];
        oldAbs+=eOld<0 ? -eOld : eOld; oldBias+=eOld;
        newAbs+=eNew<0 ? -eNew : eNew; newBias+=eNew;
        if (eOld*eOld<eNew*eNew) { oldWins+=1; }
        n+=1;
    }
    logger.debug("Rolling 24h origins="+n+" oldMAE="+oldAbs/n+" newMAE="+newAbs/n+
        " oldBias="+oldBias/n+" newBias="+newBias/n+" oldLowerError="+oldWins);
    Test.assert(newAbs<oldAbs);
    return true;
}

(:test)
function sparseGraphRefitFixture(logger as Test.Logger) as Boolean {
    var now=Time.now().value();
    HistoryStore.clear();
    var day=now/86400;
    var t=day*86400+1200;
    var data=new [0]b;
    SampleCodec.put(data,t,9970,0);
    SampleCodec.put(data,t+1800,9960,1);
    Storage.setValue(HistoryStore.key(day%17),data);
    var g=new GraphData(t+1800,604800);
    for (var i=0;i<30 && !g.done;i+=1) { g.step(); }
    Test.assert(g.done && g.fitted && g.count==2);
    Test.assertEqual(g.at(0),t);
    Test.assertEqual(g.at(95),t+1800);
    Test.assertEqual(g.next(0,1),95);
    Test.assert(g.charging(95));
    Test.assert(g.level(0)>99.69 && g.level(0)<99.71);
    HistoryStore.clear();
    return true;
}

(:test)
function adaptiveSpikeAndRecoveryFixture(logger as Test.Logger) as Boolean {
    var now=1800000000;
    var start=now-72*3600;
    var isolated=new AnalyticsAccumulator(now,start,Config.read(),null);
    var easing=new AnalyticsAccumulator(now,start,Config.read(),null);
    var level=10000;
    for (var i=0;i<=72;i+=1) {
        isolated.add(start+i*3600,10000-i*25-(i==72 ? 190 : 0),0);
        easing.add(start+i*3600,level,0);
        level-=i<60 ? 40 : 12;
    }
    var spike=AnalyticsEngine.summarize(isolated,80.1,null,20);
    Test.assertEqual(spike["estChange"],0);
    Test.assert(spike["dailyDrain"]>=6.0 && spike["dailyDrain"]<7.6);
    var recovery=AnalyticsEngine.summarize(easing,75.0,null,20);
    Test.assertEqual(recovery["estChange"],-1);
    Test.assert(recovery["dailyDrain"]>2.8 && recovery["dailyDrain"]<6.0);
    return true;
}
