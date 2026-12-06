// MessageView.mc
// A simple full-screen message popup (e.g. the "max alarms reached" notice).
// Text uses measured line spacing. UP/DOWN scroll longer notices; BACK closes.

import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

class MessageView extends WatchUi.View {

    private var _msg as String;
    private var _w as Number = 360;
    private var _h as Number = 360;
    private var _cx as Number = 180;
    private var _lines as Array = [];
    private var _font as Graphics.FontType = Graphics.FONT_XTINY;
    private var _lineH as Number = 0;
    private var _top as Number = 0;
    private var _bottom as Number = 0;
    private var _first as Number = 0;
    private var _visible as Number = 1;
    private var _built as Boolean = false;

    function initialize(msg as String) {
        View.initialize();
        _msg = msg;
    }

    function onLayout(dc as Graphics.Dc) as Void {
        _w = dc.getWidth();  _h = dc.getHeight();
        _cx = _w / 2;
        _built = false;
    }

    private function prepareLayout(dc as Graphics.Dc) as Void {
        if (_built && _w == dc.getWidth() && _h == dc.getHeight()) { return; }
        _w = dc.getWidth();
        _h = dc.getHeight();
        _cx = _w / 2;
        _font = Ui.bodyFont(24);
        _lineH = dc.getFontHeight(_font)+2;
        _top = _h*20/100;
        _bottom = _h*80/100;
        _lines = [];
        var explicit = splitLines(_msg);
        for (var i=0;i<explicit.size();i++) {
            if (explicit[i].length() == 0) { _lines.add(""); continue; }
            var wrapped = ChoiceView.wrap(dc,explicit[i],_font,_w*64/100);
            for (var j=0;j<wrapped.size();j++) { _lines.add(wrapped[j]); }
        }
        _visible = (_bottom-_top)/_lineH;
        if (_visible < 1) { _visible = 1; }
        if (_visible > _lines.size()) { _visible = _lines.size(); }
        _built = true;
        clampScroll();
    }

    private function clampScroll() as Void {
        var last = _lines.size()-_visible;
        if (_first > last) { _first = last; }
        if (_first < 0) { _first = 0; }
    }
    function scroll(delta as Number) as Void {
        _first += delta; clampScroll(); WatchUi.requestUpdate();
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        prepareLayout(dc);
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();
        var y = _top+(_bottom-_top-_visible*_lineH)/2;
        dc.setClip((_w-_w*64/100)/2,_top,_w*64/100,_bottom-_top);
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        for (var i=0;i<_visible;i++) {
            dc.drawText(_cx,y+i*_lineH,_font,_lines[_first+i],Graphics.TEXT_JUSTIFY_CENTER);
        }
        dc.clearClip();
        if (_first > 0) { Ui.scrollArrow(dc,_w,_h,true); }
        if (_first+_visible < _lines.size()) { Ui.scrollArrow(dc,_w,_h,false); }
        Ui.back(dc, _w, _h, "OK");
    }

    (:testSupport)
    function layoutInfo() as Array {
        return [_first,_visible,_lines,_w*64/100,_top,_bottom,_lineH,_font];
    }

    // Splits a message on "|" into explicit lines.
    static function splitLines(s as String) as Array {
        var out = [];
        var start = 0;
        for (var i = 0; i < s.length(); i++) {
            if (s.substring(i, i + 1).equals("|")) {
                out.add(s.substring(start, i));
                start = i + 1;
            }
        }
        out.add(s.substring(start, s.length()));
        return out;
    }
}

class MessageDelegate extends WatchUi.BehaviorDelegate {
    private function scroll(delta as Number) as Void {
        var view = WatchUi.getCurrentView()[0];
        if (view instanceof MessageView) { view.scroll(delta); }
    }
    function onPreviousPage() as Boolean { scroll(-1); return true; }
    function onNextPage() as Boolean { scroll(1); return true; }
    function initialize() { BehaviorDelegate.initialize(); }
    function onBack() as Boolean { WatchUi.popView(WatchUi.SLIDE_DOWN); return true; }
    function onSelect() as Boolean { WatchUi.popView(WatchUi.SLIDE_DOWN); return true; }
    function onTap(evt as WatchUi.ClickEvent) as Boolean { WatchUi.popView(WatchUi.SLIDE_DOWN); return true; }
}
