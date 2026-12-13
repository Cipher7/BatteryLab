import Toybox.Lang;

(:background)
module ChargeLogic {
    function meaningful(initial, finalLevel, threshold) {
        return initial instanceof Number && finalLevel instanceof Number &&
            initial >= 0 && initial <= 10000 && finalLevel >= 0 && finalLevel <= 10000 &&
            finalLevel - initial >= threshold * 100;
    }
    function probable(previous, current, elapsed) {
        return previous instanceof Number && current instanceof Number &&
            elapsed >= 3600 && current - previous >= 500;
    }
}
