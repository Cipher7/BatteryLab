module IntervalPolicy {
    // A two-hour ceiling admits delayed saver samples without treating long gaps as coverage.
    const MAX_GAP = 7200;
    function observed(a,b) { return b-a>=120 && b-a<=MAX_GAP; }
    function valid(aTime,aLevel,aFlags,bTime,bLevel,bFlags) {
        if (!SampleCodec.valid(aTime,aLevel,aFlags) || !SampleCodec.valid(bTime,bLevel,bFlags)) { return false; }
        if (!observed(aTime,bTime)) { return false; }
        if (((aFlags | bFlags) & 13) != 0) { return false; } // external, charge edge, probable recharge
        if (bLevel-aLevel > 100) { return false; } // large unexplained rise
        return true;
    }
    function drop(aLevel,bLevel) { return (aLevel-bLevel) / 100.0; }
}
