module RuntimePredictor {
    function sort(values) {
        for (var j=1;j<values.size();j+=1) {
            var v=values[j];
            var k=j-1;
            while (k>=0 && values[k]>v) { values[k+1]=values[k]; k-=1; }
            values[k+1]=v;
        }
    }
    function median(values) {
        var n=values.size();
        return n%2==1 ? values[n/2] : (values[n/2-1]+values[n/2])/2.0;
    }
    function empiricalVariation(rates) {
        if (rates.size()<3) { return null; }
        sort(rates);
        var center=median(rates);
        for (var i=0;i<rates.size();i+=1) {
            var deviation=rates[i]-center;
            rates[i]=deviation<0 ? -deviation : deviation;
        }
        sort(rates);
        return median(rates);
    }
    function apply(result,now,battery,target,rate,variation) {
        if (rate==null || rate<=0.02 || battery<0 || battery>100) { return; }
        var daily=24.0*rate;
        result["etaDays"]=battery/daily;
        result["fullDays"]=100.0/daily;
        var remaining=battery-target;
        if (remaining<0) { remaining=0; }
        var threshold=remaining/daily;
        result["thresholdDays"]=threshold;
        var seconds=(threshold*86400).toNumber();
        if (seconds>=0 && seconds<2147483647-now) { result["chargeBy"]=now+seconds; }
        if (variation!=null && variation>0.005 && rate-1.5*variation>0.02) {
            result["rangeLowDays"]=battery/(24.0*(rate+1.5*variation));
            result["rangeHighDays"]=battery/(24.0*(rate-1.5*variation));
        }
    }
    (:testSupport)
    function predict(now,battery,target,rate,variation) {
        var result={};
        apply(result,now,battery,target,rate,variation);
        return result;
    }
}
