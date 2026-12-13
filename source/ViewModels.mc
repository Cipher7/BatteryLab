module ViewModels {
    (:testSupport)
    function page(name,model,meta) {
        if (model == null) { return null; }
        var base = {"status"=>model["stale"] ? "stale" : model["confidence"],
            "dataAt"=>model["dataAt"],"battery"=>model["battery"],
            "connected"=>model["connected"],"sourceRevision"=>model["revision"]};
        if (name.equals("overview")) {
            base["etaDays"] = model["etaDays"];
            base["nativeEtaDays"] = model["nativeEtaDays"];
            base["dailyDrain"] = model["dailyDrain"];
            base["sinceChargeSeconds"] = model["cycleKnown"] ? model["now"]-model["cycleStart"] : null;
            base["trackingSeconds"] = model["trackingStart"] == null ? null : model["now"]-model["trackingStart"];
            base["insight"] = model["insight"];
        } else if (name.equals("history")) {
            base["from"] = model["firstValid"];
            base["to"] = model["lastValid"];
            base["retainedNet"] = model["retainedNet"];
            base["coverage"] = model["retainedCoverage"];
            base["activityMarker"] = model["lastActivity"];
            base["observedOnly"] = true;
        } else if (name.equals("drain")) {
            base["bins"] = model["bins"];
            base["worstBin"] = model["worstBin"];
            base["acceleration"] = model["acceleration"];
            base["dayRate"] = model["dayRate"];
            base["nightRate"] = model["nightRate"];
            base["nightChange"] = model["nightChange"];
            base["activityMix"] = model["activityMix"];
            base["activityStatus"] = model["activityStatus"];
        } else if (name.equals("forecast")) {
            base["etaDays"] = model["etaDays"];
            base["rangeLowDays"] = model["rangeLowDays"];
            base["rangeHighDays"] = model["rangeHighDays"];
            base["thresholdDays"] = model["thresholdDays"];
            base["chargeBy"] = model["chargeBy"];
            base["target"] = model["target"];
            base["nativeEtaDays"] = model["nativeEtaDays"];
            base["fullDays"] = model["fullDays"];
            base["noWorkoutScenario"] = model["noWorkoutScenario"];
        } else if (name.equals("activity")) {
            base["lastActivity"] = model["lastActivity"];
            base["exactDuration"] = null;
            base["exactLoss"] = null;
            base["excess"] = null;
        } else if (name.equals("state")) {
            base["state"] = model["connected"] ? "CONNECTED" : CoreEngine.state(meta);
            base["sessionStart"] = meta["connected"] == 1 ? meta["session"] : null;
            base["sessionGain"] = meta["connected"] == 1 && meta["sessionLevel"] >= 0 ?
                model["battery"]-meta["sessionLevel"]/100.0 : null;
            base["sessionObservedOnly"] = true;
        } else { return null; }
        return base;
    }
}
