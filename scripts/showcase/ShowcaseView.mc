import Toybox.Application.Storage;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.Timer;
import Toybox.WatchUi;

// Only this module is available to the restricted glance context.
(:glance, :background)
module ShowcaseInputs {
    var reading=null;
    var clock=null;

    function now() {
        if (clock!=null) { return clock; }
        var stamp=Time.now().value();
        var local=Gregorian.info(new Time.Moment(stamp),Time.FORMAT_SHORT);
        clock=stamp-local.hour*3600-local.min*60-local.sec+57600;
        return clock;
    }

    function stats() {
        if (reading==null) { reading=new ShowcaseStats(); }
        return reading;
    }
}

(:glance, :background)
class ShowcaseStats {
    var battery;
    var charging;
    var batteryInDays=25;

    function initialize() {
        charging="@SCENARIO@".equals("charging");
        var observed=Storage.getValue("showcaseLevel");
        battery=observed==null ? 81.0 : observed;
    }
}

class ShowcaseView extends MainView {
    var fixtureTimer;
    var slot=-3;
    var level=8500;
    var ready=false;
    var returnToBattery=false;
    var reporting=true;
    var frame=0;
    var tour="@TOUR@";
    var kind="@SCENARIO@";

    function initialize() {
        MainView.initialize();
        fixtureTimer=new Timer.Timer();
    }

    function onHide() {
        fixtureTimer.stop();
        MainView.onHide();
    }

    function onShow() {
        if (!ready) { fixtureTimer.start(method(:seed),50,false); }
    }

    function seed() {
        if (slot==-3) { Storage.clearValues(); }
        var end=ShowcaseInputs.now();
        if (kind.equals("learning")) {
            level=8100;
            CoreEngine.process(end,level,false,2);
            ready=true;
        } else if (kind.equals("charging")) {
            var chargingStart=end-4*1200;
            for (var i=0;i<=5;i+=1) {
                CoreEngine.process(chargingStart+(i-1)*1200,6200+i*360,i>0,2);
            }
            level=8000;
            ready=true;
        } else {
            // Run a few real writes per timer slice so the simulator watchdog
            // stays responsive, then release the fixture timer after startup.
            for (var i=0;i<2 && slot<=288;i+=1) {
                sample(end-288*1200+slot*1200);
                slot+=1;
            }
            ready=slot>288;
        }
        if (!ready) {
            fixtureTimer.start(method(:seed),50,false);
            return;
        }
        Storage.setValue("showcaseLevel",level/100.0);
        ShowcaseInputs.reading=null;
        if (!kind.equals("charging") && !kind.equals("learning")) {
            returnToBattery=true;
            key(WatchUi.KEY_UP);
        }
        WatchUi.requestUpdate();
    }

    function sample(at) {
        // A meaningful recharge ends the previous cycle before four days of
        // retained observations. A minor top-up in the afternoon leaves it intact.
        if (slot==-2) { level=8600; }
        if (slot==-1 || slot==0) { level=9850; }
        var local=Gregorian.info(new Time.Moment(at),Time.FORMAT_SHORT);
        var night=local.hour>=23 || local.hour<7;
        var fast=kind.equals("insight");
        var topUp=kind.equals("coverage") ? 210 : 278;
        var connected=slot==-2 || slot==-1 || slot==topUp || slot==topUp+1;
        if (slot==topUp+1 && !fast) { level+=230; }
        else if (slot>0 && !connected && slot!=topUp+2) {
            var loss=night ? 3 : 8;
            if (fast && slot>216) { loss=night ? 8 : 19; }
            level-=loss;
            if (local.hour==14 && local.min==20) {
                level-=37;
                ActivityEvents.record(at,1,0);
            }
        }
        CoreEngine.process(at,level,connected,2);
    }

    function onUpdate(dc) {
        if (!ready) { UiKit.clear(dc); return; }
        MainView.onUpdate(dc);
        if (AnalyticsEngine.memoryLimited || (graph!=null && graph.memoryLimited)) {
            System.println("SHOWCASE ERROR memory guard: "+System.getSystemStats().freeMemory);
            return;
        }
        if (!reporting || AnalyticsEngine.isPending() || (graph!=null && !graph.done)) { return; }
        if (returnToBattery) {
            if (model==null || model["etaDays"]==null || model["rate24"]==null ||
                model["dayRate"]==null || model["nightRate"]==null ||
                !("Good".equals(model["confidence"]) || "Limited".equals(model["confidence"])) ||
                (kind.equals("insight") && model["insight"]==null)) {
                System.println("SHOWCASE ERROR unsupported fixture");
                reporting=false;
                return;
            }
            System.println("SHOWCASE model "+model["confidence"]+" "+model["covered24"]+"s valid; battery "+ShowcaseInputs.stats().battery);
            returnToBattery=false;
            if (tour.equals("insight")) {
                pageIndex=0;
                key(WatchUi.KEY_ENTER);
            } else if (tour.equals("coverage")) {
                key(WatchUi.KEY_UP);
            } else {
                key(WatchUi.KEY_DOWN);
            }
            return;
        }
        System.println("SHOWCASE READY "+kind);
        if (tour.equals("normal")) {
            var names=["01-battery-overview","02-history","drain-partial","04-forecast","06-day-night"];
            System.println("SHOWCASE FRAME "+names[frame]);
            if (frame<4) { fixtureTimer.start(method(:advance),7200,false); }
        } else if (tour.equals("insight")) {
            System.println("SHOWCASE FRAME 07-insights");
        } else if (tour.equals("coverage")) {
            System.println("SHOWCASE FRAME 03-drain");
        }
        reporting=false;
    }

    function advance() {
        frame+=1;
        reporting=true;
        if (frame==4) {
            key(WatchUi.KEY_UP);
            key(WatchUi.KEY_ENTER);
        } else {
            key(WatchUi.KEY_DOWN);
        }
    }
}
