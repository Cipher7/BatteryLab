import Toybox.Graphics;
import Toybox.WatchUi;
import Toybox.System;
import Toybox.Time;
import Toybox.Application.Storage;
import Toybox.Lang;

// Restricted glance context: live stats, metadata and scalar summary only.
(:glance)
class BatteryGlance extends WatchUi.GlanceView {
    function initialize() { GlanceView.initialize(); }
    function nativeDays(v) {
        var whole=v.toNumber();
        return v-whole<0.05 ? whole.toString()+"d" : v.format("%.1f")+"d";
    }
    function fit(dc,s,font,width) {
        var n=s.length();
        while (n>0 && dc.getTextWidthInPixels(s,font)>width) {
            n-=1; s=s.substring(0,n);
        }
        return s;
    }
    function onUpdate(dc) {
        dc.setColor(Graphics.COLOR_BLACK,Graphics.COLOR_WHITE); dc.clear();
        var width=dc.getWidth();
        var stats=System.getSystemStats();
        var level=stats!=null && stats.battery!=null && stats.battery>=0 && stats.battery<=100 ? stats.battery : null;
        var battery=level==null ? "" : level.format("%.0f")+"%";
        var batteryWidth=dc.getTextWidthInPixels(battery,Graphics.FONT_XTINY);
        dc.setColor(Graphics.COLOR_BLACK,Graphics.COLOR_TRANSPARENT);
        dc.drawText(5,1,Graphics.FONT_XTINY,fit(dc,"BATTERYLAB",Graphics.FONT_XTINY,width-batteryWidth-18),Graphics.TEXT_JUSTIFY_LEFT);
        if (!battery.equals("")) { dc.drawText(width-5,1,Graphics.FONT_XTINY,battery,Graphics.TEXT_JUSTIFY_RIGHT); }
        var connected=stats!=null && stats.charging==true;
        if (connected) {
            var meta=Storage.getValue("meta1");
            var gainText="";
            if (meta instanceof Dictionary && meta["sessionLevel"] instanceof Number &&
                meta["sessionLevel"]>=0 && level!=null && level>meta["sessionLevel"]/100.0) {
                gainText="+"+(level-meta["sessionLevel"]/100.0).format("%.0f")+"pt";
            }
            var chargingWidth=width-10;
            if (!gainText.equals("")) { chargingWidth-=dc.getTextWidthInPixels(gainText,Graphics.FONT_XTINY)+8; }
            dc.drawText(5,27,Graphics.FONT_SMALL,fit(dc,"Charging",Graphics.FONT_SMALL,chargingWidth),Graphics.TEXT_JUSTIFY_LEFT);
            if (!gainText.equals("")) {
                dc.drawText(width-5,28,Graphics.FONT_XTINY,gainText,Graphics.TEXT_JUSTIFY_RIGHT);
            }
            return;
        }
        var meta=Storage.getValue("meta1");
        var cfg=Config.read();
        var cache=null;
        if (meta instanceof Dictionary && meta["v"]==1 && meta["rev"] instanceof Number) {
            cache=SummaryStore.read(SummaryStore.token(meta,cfg["rev"]),Time.now().value());
        }
        var eta=SummaryStore.eta(cache,level);
        if (eta!=null && ("Limited".equals(cache["confidence"]) || "Good".equals(cache["confidence"]))) {
            var rightText="EST";
            var normalWidth=width-dc.getTextWidthInPixels(rightText,Graphics.FONT_XTINY)-18;
            dc.drawText(5,27,Graphics.FONT_SMALL,fit(dc,"~"+eta.format("%.0f")+"d",Graphics.FONT_SMALL,normalWidth),Graphics.TEXT_JUSTIFY_LEFT);
            dc.drawText(width-5,28,Graphics.FONT_XTINY,rightText,Graphics.TEXT_JUSTIFY_RIGHT);
            return;
        }
        if (stats!=null && stats has :batteryInDays && stats.batteryInDays!=null && stats.batteryInDays>0) {
            var learningWidth=width-dc.getTextWidthInPixels("GARMIN",Graphics.FONT_XTINY)-18;
            dc.drawText(5,27,Graphics.FONT_SMALL,fit(dc,nativeDays(stats.batteryInDays),Graphics.FONT_SMALL,learningWidth),Graphics.TEXT_JUSTIFY_LEFT);
            dc.drawText(width-5,28,Graphics.FONT_XTINY,"GARMIN",Graphics.TEXT_JUSTIFY_RIGHT);
        } else {
            dc.drawText(5,27,Graphics.FONT_SMALL,"Learning",Graphics.TEXT_JUSTIFY_LEFT);
        }
    }
}
