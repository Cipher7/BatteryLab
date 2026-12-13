import Toybox.Application.Storage;
import Toybox.Lang;
import Toybox.System;

// Foreground only. Reads one bounded UTC day at a time; never materializes history.
module HistoryReader {
    var empty = new [0]b;
    // A full legacy value retains 1,120 bytes in the target simulator
    // (920 for a bare ByteArray). Budget two legacy-sized copies and 832
    // bytes for the VM call and decode. Hardware transient peak is pending.
    const READ_HEADROOM = 3072;
    function enoughMemory(freeBytes) { return freeBytes == null || freeBytes >= READ_HEADROOM; }
    (:testSupport)
    function scan(now, consumer) {
        var firstDay = ((now - HistoryStore.RETAIN) / 86400).toNumber();
        var lastDay = (now / 86400).toNumber();
        for (var day = firstDay; day <= lastDay; day += 1) {
            scanDay(now,day,consumer);
        }
    }
    (:testSupport)
    function scanDay(now,day,consumer) {
        var data = dayData(day);
        if (data == null) { return; }
        scanByteSlice(now,day,data,0,HistoryStore.LIMIT,consumer);
    }
    function dayData(day) {
        // Storage.getValue deserializes the entire value before type checks.
        // Leave a reserve for that transient allocation and the next frame.
        // A null result means the scan must stop, not infer an empty day.
        var stats = System.getSystemStats();
        if (stats != null && !enoughMemory(stats.freeMemory)) {
            return null;
        }
        stats = null;
        var slot = ((day % HistoryStore.SLOTS) + HistoryStore.SLOTS) % HistoryStore.SLOTS;
        var data = HistoryStore.bytes(Storage.getValue(HistoryStore.key(slot)),day);
        return data == null ? empty : data;
    }
    // Returns next record index, or -1 when this bounded day is complete.
    function scanByteSlice(now,day,data,startRecord,maxRecords,consumer) {
        var endRecord = startRecord+maxRecords;
        if (endRecord > HistoryStore.LIMIT) { endRecord = HistoryStore.LIMIT; }
        for (var i = startRecord*7; i + 7 <= data.size() && i < endRecord*7; i += 7) {
            if (SampleCodec.good(data,i)) {
                var t = SampleCodec.time(data,i);
                if ((t/86400).toNumber() == day && t >= now-HistoryStore.RETAIN && t <= now+300) {
                    consumer.add(t,SampleCodec.level(data,i),data[i+6]);
                }
            }
        }
        if (endRecord*7 >= data.size() || endRecord >= HistoryStore.LIMIT) { return -1; }
        return endRecord;
    }
}
