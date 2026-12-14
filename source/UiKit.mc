import Toybox.Graphics;
import Toybox.Time;
import Toybox.Time.Gregorian;

// Instinct 2 / Solar: 176x176 semi-octagon, upper-right 62x62 circle.
// y values are top edges. Every text call measures the native font and fits
// the entire glyph box into the conservative physical mask.
module UiKit {
    const HERO = Graphics.FONT_LARGE;
    const VALUE = Graphics.FONT_SMALL;
    const LABEL = Graphics.FONT_XTINY;
    const CONTENT_TOP=77;
    const PLOT_TOP=74;
    const PLOT_BOTTOM=109;
    function clear(dc) {
        dc.setColor(Graphics.COLOR_WHITE,Graphics.COLOR_BLACK);
        dc.clear();
        dc.setColor(Graphics.COLOR_WHITE,Graphics.COLOR_TRANSPARENT);
    }
    function left(y) {
        if (y < 16) { return 42; }
        if (y < 63) { return 24; }
        if (y < 119) { return 16; }
        if (y < 145) { return 22; }
        if (y < 160) { return 30; }
        return 42;
    }
    function right(y) {
        return y<63 ? 109 : 176-left(y);
    }
    function bandLeft(y,h) { var a=left(y); var b=left(y+h); return a>b ? a : b; }
    function bandRight(y,h) { var a=right(y); var b=right(y+h); return a<b ? a : b; }
    function fit(dc,s,font,width) {
        if (s==null || width<=0) { return ""; }
        if (dc.getTextWidthInPixels(s,font)<=width) { return s; }
        return "";
    }
    function fits(dc,s,font,width) { return s!=null && dc.getTextWidthInPixels(s,font)<=width; }
    (:testSupport)
    function intersects(ax,ay,aw,ah,bx,by,bw,bh) {
        return ax<bx+bw && bx<ax+aw && ay<by+bh && by<ay+ah;
    }
    function inBox(dc,y,s,font,x1,x2,justify) {
        var h=dc.getFontHeight(font);
        if (y<0 || y+h>170) { return false; }
        var l=bandLeft(y,h); var r=bandRight(y,h);
        if (x1>l) { l=x1; } if (x2<r) { r=x2; }
        if (r<=l) { return false; }
        var shown=fit(dc,s,font,r-l);
        if (shown.equals("")) { return false; }
        var x=justify==Graphics.TEXT_JUSTIFY_RIGHT ? r : justify==Graphics.TEXT_JUSTIFY_CENTER ? (l+r)/2 : l;
        dc.drawText(x,y,font,shown,justify);
        return true;
    }
    function line(dc,y,s,font) { return inBox(dc,y,s,font,0,176,Graphics.TEXT_JUSTIFY_CENTER); }
    function small(dc,x,y,s) { return inBox(dc,y,s,LABEL,x,176,Graphics.TEXT_JUSTIFY_LEFT); }
    function header(dc,title,sub) { headerAt(dc,title,sub,25); }
    function headerAt(dc,title,sub,y) {
        // Local x=113 is the SDK circle rectangle. Keep the bezel ring clear
        // and use a complete shorter heading if the native font needs it.
        var shown=title;
        if (!fits(dc,shown,LABEL,81)) {
            if (title.equals("FORECAST")) { shown="OUTLOOK"; }
            else if (title.equals("BREAKDOWN")) { shown="DETAIL"; }
        }
        if (fits(dc,shown,LABEL,81)) {
            dc.drawText(20,y,LABEL,shown,Graphics.TEXT_JUSTIFY_LEFT);
        }
        if (sub!=null && !sub.equals("")) {
            var circleFont=fits(dc,sub,VALUE,49) ? VALUE : LABEL;
            if (!fits(dc,sub,circleFont,49)) { return; }
            // Separate circle region; the main display mask does not apply here.
            dc.drawText(145,21,circleFont,sub,Graphics.TEXT_JUSTIFY_CENTER);
        }
    }
    function separator(dc,y) {
        var x1=bandLeft(y,1); var x2=bandRight(y,1);
        dc.drawLine(x1+16,y,x2-16,y);
    }
    function row(dc,y,label,val) {
        var h=dc.getFontHeight(LABEL); var l=bandLeft(y,h); var r=bandRight(y,h);
        var split=(l+r)/2;
        inBox(dc,y,label,LABEL,l,split-3,Graphics.TEXT_JUSTIFY_LEFT);
        inBox(dc,y,val,LABEL,split+3,r,Graphics.TEXT_JUSTIFY_RIGHT);
    }
    // Use the complete line boxes, with the last drawable pixel at y+h-1.
    function metricRow(dc,y,label,value) {
        var h=dc.getFontHeight(VALUE);
        var l=bandLeft(y,h-1);
        var r=bandRight(y,h-1);
        if (y<63 || y+h>170) { return false; }
        var room=r-l-dc.getTextWidthInPixels(label,LABEL)-3;
        var font=VALUE;
        if (!fits(dc,value,font,room)) {
            // Keep a complete value in the same native family at the readable minimum.
            font=LABEL;
            if (!fits(dc,value,font,room)) { return false; }
        }
        dc.drawText(l,y,LABEL,label,Graphics.TEXT_JUSTIFY_LEFT);
        dc.drawText(r,y,font,value,Graphics.TEXT_JUSTIFY_RIGHT);
        return true;
    }
    function coveragePixels(seconds,width) {
        if (seconds<=0) { return 0; }
        if (seconds>=86400) { return width; }
        return (seconds*width/86400).toNumber();
    }
    function plotY(level,low,high) {
        if (level>=high) { return PLOT_TOP; }
        if (level<=low || high<=low) { return PLOT_BOTTOM; }
        return PLOT_BOTTOM-((level-low)*(PLOT_BOTTOM-PLOT_TOP)/(high-low)+0.5).toNumber();
    }
    function info(dc,label,value,sub) {
        line(dc,67,label,VALUE);
        line(dc,97,value,HERO);
        if (sub!=null) { line(dc,135,sub,LABEL); }
    }
    function value(v,fmt,suffix) { return v==null ? "" : v.format(fmt)+suffix; }
    function days(v) { return value(v,"%.1f","d"); }
    function garminDays(v) {
        if (v==null || v<0) { return ""; }
        var whole=v.toNumber();
        return v-whole<0.05 ? whole.toString()+"d" : days(v);
    }
    function age(seconds) {
        if (seconds==null || seconds<0) { return ""; }
        if (seconds<3600) { return (seconds/60).toNumber()+"m"; }
        if (seconds<86400) { return (seconds/3600).toNumber()+"h"; }
        return (seconds/86400).toNumber()+"d "+((seconds%86400)/3600).toNumber()+"h";
    }
    function duration(seconds) {
        if (seconds==null || seconds<0) { return ""; }
        var minutes=(seconds/60).toNumber();
        if (minutes<60) { return minutes+"m"; }
        if (minutes>=1440) { return age(seconds.toNumber()); }
        return (minutes/60)+"h "+(minutes%60)+"m";
    }
    function spanBadge(seconds) {
        if (seconds<3600) { return duration(seconds); }
        if (seconds<86400) { return "~"+(seconds/3600.0).format("%.0f")+"h"; }
        return "~"+(seconds/86400.0).format("%.0f")+"d";
    }
    function estimate(v,confidence) {
        if (v==null) { return ""; }
        if (v<1 && v>0) { return "~"+(v*24.0).format("%.0f")+"h"; }
        return ("Good".equals(confidence) ? "" : "~")+v.format("%.0f")+"d";
    }
    function endpoint(t,clock) {
        if (t==null || t<=0) { return ""; }
        var d=Gregorian.info(new Time.Moment(t),Time.FORMAT_SHORT);
        return clock ? d.hour.format("%02d")+":"+d.min.format("%02d") : d.month+"/"+d.day;
    }
    function chargeDate(t) {
        if (t==null || t<=0) { return ""; }
        var d=Gregorian.info(new Time.Moment(t),Time.FORMAT_MEDIUM);
        return d.month+" "+d.day;
    }
    function date(t) {
        if (t==null || t<=0) { return ""; }
        var d=Gregorian.info(new Time.Moment(t),Time.FORMAT_SHORT);
        return d.month+"/"+d.day+" "+d.hour.format("%02d")+":"+d.min.format("%02d");
    }
}
