(function () {
    'use strict';
    var DESIGN_W = 1920, DESIGN_H = 1080, MIN_SCALE = 1.0, MAX_SCALE = 1.5;
    function computeScale() {
        var w = window.innerWidth || DESIGN_W;
        var h = window.innerHeight || DESIGN_H;
        var s = Math.min(w / DESIGN_W, h / DESIGN_H);
        if (!isFinite(s) || s < MIN_SCALE) return MIN_SCALE;
        if (s > MAX_SCALE) s = MAX_SCALE;
        return Math.max(MIN_SCALE, Math.round(s * 8) / 8);
    }
    function apply() {
        var s = computeScale();
        if (s === 1) {
            document.documentElement.style.zoom = '';
            return;
        }
        document.documentElement.style.zoom = s;
        document.documentElement.style.setProperty('-webkit-font-smoothing', 'antialiased');
    }
    if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', apply);
    else apply();
    window.addEventListener('resize', apply);
})();
