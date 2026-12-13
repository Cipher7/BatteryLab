import Toybox.Lang;

(:background)
module SampleCodec {
    // 4 byte signed Unix seconds, 2 byte battery x100, 1 byte flags.
    const WIDTH = 7;
    function valid(t, level, flags) {
        return t instanceof Number && t >= 946684800 && t <= 2147483647 &&
            level instanceof Number && level >= 0 && level <= 10000 &&
            flags instanceof Number && flags >= 0 && flags <= 255;
    }
    function put(data, t, level, flags) {
        if (!valid(t, level, flags)) { return false; }
        data.add((t >> 24) & 255);
        data.add((t >> 16) & 255);
        data.add((t >> 8) & 255);
        data.add(t & 255);
        data.add((level >> 8) & 255);
        data.add(level & 255);
        data.add(flags);
        return true;
    }
    function time(data, i) {
        return ((data[i] << 24) | (data[i+1] << 16) | (data[i+2] << 8) | data[i+3]);
    }
    function level(data, i) { return (data[i+4] << 8) | data[i+5]; }
    function good(data, i) {
        if (i + 6 >= data.size()) { return false; }
        var t = time(data,i);
        var battery = level(data,i);
        return t >= 946684800 && t <= 2147483647 && battery >= 0 && battery <= 10000;
    }
}
