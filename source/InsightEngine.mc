module InsightEngine {
    function choose(model,now,night,priorNight) {
        var until=model["thresholdDays"];
        if (until!=null && until<=2.0) { return 1; }
        var change=model["acceleration"];
        if (change!=null && change>=100.0 && model["recentNet"]>=2.0) { return 2; }
        if (model["estChange"]!=0) { return 3; }
        var event=model["lastActivity"];
        if (event!=null && event["nearbyDrop"]!=null && event["nearbyDrop"]>=0.5 &&
            now-event["at"]<=86400) { return 4; }
        var nights=model["nightChange"];
        return nights!=null && nights>=50.0 && night!=null && priorNight!=null ? 5 : null;
    }
}
