import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

class SetupGuide {
    static function completed() as Boolean {
        return Application.Storage.getValue(KEY_SETUP_COMPLETE) == true;
    }
    static function shouldShow() as Boolean {
        // Never put onboarding ahead of a recoverable alarm session.
        return !completed() && AlarmStore.ringingId() == null && AlarmStore.validSnoozeId() == null;
    }
    static function finish(enabled as Boolean) as Void {
        AlarmStore.setDefaultPasscodeOn(enabled);
        Application.Storage.setValue(KEY_SETUP_COMPLETE,true);
    }
    static function title(page as Number, help as Boolean) as String {
        return help ? ["Wake Window","Active Alarm Mode","Passcode"][page]
                    : ["Active Alarm Mode","Passcode","All Set!"][page];
    }
    // All Set page. Shows the answer about to be saved, which is only
    // committed when the user presses DONE.
    static function summary(enabled as Boolean) as String {
        return (enabled ? "Passcode: ON|Master Code: " + MASTER_PASSCODE : "Passcode: OFF")
            + "||Add an alarm and turn it ON.|Keep 'Active Alarm Mode'|open overnight.||See Help in the main|menu for more details.";
    }
    static function text(page as Number, help as Boolean) as String {
        if (!help) {
            if (page == 0) {
                return "Before bed, turn your|alarm ON and open|Active Alarm Mode.||"
                    + "Leave it open overnight.|It checks the time and|collects sensor data.||Closing it stops alarms!";
            }
            if (page == 1) {
                return "A passcode adds a little|resistance to stopping|the alarm, making it harder|to turn it off half-asleep|and go back to sleep.||Turn ON passcode?";
            }
            return summary(AlarmStore.defaultPasscodeOn());
        }
        if (page == 0) {
            return "What is it?||This window gives the app|time to look for a wake|opportunity before your|set alarm time.||"
                + "It uses heart-rate trends|to look for a lighter sleep|cycle to find a time to|wake you!||"
                + "Your set time is the|latest the alarm will ring!";
        }
        if (page == 1) {
            return "What is it?|Why is it needed?||This screen checks the|time and collects sensor|data near your wake window.||"
                + "The app cannot trigger|alarms in the background|due to Garmin's developer|restrictions.||"
                + "Before bed, ensure alarm is|on, activate the \"Active Alarm|Mode\" and leave it running|overnight.||"
                + "Exiting the \"Active Alarm|Mode\" will cause the alarms|to not work!";
        }
        return "What is it?||A passcode adds a little|resistance to stopping|the alarm, making it harder|to turn it off half-asleep|and go back to sleep.||"
            + "To dismiss the alarm,|press BACK, then UP.|Then enter your code|if it's enabled.||"
            + "UP / DOWN changes a digit.|START enters it.||Master code: " + MASTER_PASSCODE + "||"
            + "Change your code in|'Passcode Setup' on the|main menu. One code is|shared by all alarms.||"
            + "The master code always|works if you forget yours!";
    }
}

// Shared renderer with compact setup and scrollable Help. Layout is measured
// using device fonts; paragraph spacing is compacted only in the setup flow.
class SetupGuideView extends WatchUi.View {
    public var page as Number = 0;
    private var _help as Boolean;
    private var _awaitingCode as Boolean = false;
    // Answer shown on All Set; saved only when DONE is pressed.
    private var _choice as Boolean = DEFAULT_PASSCODE_ON;
    private var _first as Number = 0;
    private var _visible as Number = 1;
    private var _lines as Array = [];
    private var _titles as Array = [];
    private var _offsets as Array = [];
    private var _builtPage as Number = -1;
    private var _w as Number = 0;
    private var _h as Number = 0;
    private var _titleFont as Graphics.FontType = Graphics.FONT_SMALL;
    private var _bodyFont as Graphics.FontType = Graphics.FONT_XTINY;
    private var _fontsReady as Boolean = false;
    private var _lineH as Number = 0;
    private var _titleH as Number = 0;
    private var _top as Number = 0;
    private var _bottom as Number = 0;
    private var _textW as Number = 0;
    private var _contentH as Number = 0;

    function initialize(help as Boolean) { View.initialize(); _help = help; }
    function isHelp() as Boolean { return _help; }
    function isChoice() as Boolean { return !_help && page == 1; }

    private function wrapped(dc as Graphics.Dc, text as String, font as Graphics.FontType) as Array {
        var result = [];
        var explicit = MessageView.splitLines(text);
        for (var i=0;i<explicit.size();i++) {
            if (explicit[i].length() == 0) { result.add(""); continue; }
            var lines = ChoiceView.wrap(dc,explicit[i],font,_textW);
            for (var j=0;j<lines.size();j++) { result.add(lines[j]); }
        }
        return result;
    }
    private function fonts() as Void {
        if (_fontsReady) { return; }
        _fontsReady = true;
        try {
            if (Graphics has :getVectorFont) {
                var title = Graphics.getVectorFont({:face=>["RobotoCondensedBold","RobotoBold"],:size=>24});
                if (title != null) { _titleFont = title; }
                var body = Graphics.getVectorFont({:face=>["RobotoCondensedRegular","RobotoRegular"],:size=>22});
                if (body != null) { _bodyFont = body; }
            }
        } catch (e) { }
    }
    function prepareLayout(dc as Graphics.Dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        if (_builtPage == page && _w == w && _h == h) { return; }
        _w = w; _h = h;
        fonts();
        _textW = w*64/100;
        _top = _help ? h*31/100 : h*25/100;
        _bottom = _help ? h*75/100 : h*84/100;
        _titleH = dc.getFontHeight(_titleFont)+2;
        _lineH = dc.getFontHeight(_bodyFont)+2;
        var body = (!_help && page == 2) ? SetupGuide.summary(_choice) : SetupGuide.text(page,_help);
        _lines = wrapped(dc,body,_bodyFont);
        _titles = wrapped(dc,SetupGuide.title(page,_help),_titleFont);
        _visible = (_bottom-_top)/_lineH;
        if (_visible < 1) { _visible = 1; }
        _offsets = [];
        _contentH = 0;
        for (var i=0;i<_lines.size();i++) {
            _offsets.add(_contentH);
            _contentH += (!_help && _lines[i].length() == 0) ? _lineH/3 : _lineH;
        }
        if (!_help) { _visible = _lines.size(); }
        _builtPage = page;
        clampScroll();
    }
    private function clampScroll() as Void {
        var last = _help ? _lines.size()-_visible : 0;
        if (last < 0) { last = 0; }
        if (_first > last) { _first = last; }
        if (_first < 0) { _first = 0; }
    }
    function scroll(delta as Number) as Void {
        if (!_help) { return; }
        _first += delta; clampScroll(); WatchUi.requestUpdate();
    }
    function advance() as Boolean {
        if (isChoice()) { return false; }
        if (page == 2) {
            // Commit the answer only on DONE, so going back never leaves
            // a half-finished setup marked complete.
            if (!_help) { SetupGuide.finish(_choice); }
            return true;
        }
        page++; _first = 0; WatchUi.requestUpdate();
        return false;
    }
    function previous() as Boolean {
        if (page == 0) { return false; }
        page--; _first = 0; _awaitingCode = false; WatchUi.requestUpdate();
        return true;
    }
    function choosePasscode(enabled as Boolean) as Boolean {
        if (!isChoice()) { return false; }
        _awaitingCode = enabled;
        if (!enabled) { completeChoice(false); }
        return true;
    }
    function passcodeSaved() as Void {
        if (isChoice() && _awaitingCode) { completeChoice(true); }
    }
    private function completeChoice(enabled as Boolean) as Void {
        _choice = enabled;
        _awaitingCode = false;
        page = 2; _first = 0; _builtPage = -1;
        WatchUi.requestUpdate();
    }
    function onUpdate(dc as Graphics.Dc) as Void {
        prepareLayout(dc);
        dc.setColor(Graphics.COLOR_BLACK,Graphics.COLOR_BLACK); dc.clear();
        var center = Graphics.TEXT_JUSTIFY_CENTER;
        dc.setColor(Graphics.COLOR_WHITE,Graphics.COLOR_TRANSPARENT);
        for (var t=0;t<_titles.size();t++) {
            dc.drawText(_w/2,_h*10/100+t*_titleH,_titleFont,_titles[t],center);
        }
        dc.setClip((_w-_textW)/2,_top,_textW,_bottom-_top);
        var startY = _help ? _top : _top+(_bottom-_top-_contentH)/2;
        for (var i=0;i<_visible && _first+i<_lines.size();i++) {
            var y = _help ? _top+i*_lineH : startY+_offsets[i];
            dc.drawText(_w/2,y,_bodyFont,_lines[_first+i],center);
        }
        dc.clearClip();
        if (isChoice()) {
            Ui.at(dc,_w,_h,UI_DEG_UP,UI_GREEN,"YES");
            Ui.at(dc,_w,_h,UI_DEG_DOWN,UI_RED,"NO");
        } else {
            Ui.start(dc,_w,_h,page == 2 ? "DONE" : "NEXT");
            if (_help) {
                dc.setColor(0xAAAAAA,Graphics.COLOR_TRANSPARENT);
                var hint = (_first+_visible < _lines.size()) ? "Scroll for more" : "End of page";
                dc.drawText(_w/2,_h*81/100,Graphics.FONT_XTINY,hint,center);
                if (_first > 0) { Ui.scrollArrow(dc,_w,_h,true); }
                if (_first+_visible < _lines.size()) { Ui.scrollArrow(dc,_w,_h,false); }
            }
        }
        // Leaving setup early doesn't complete it, so it returns next launch.
        Ui.back(dc,_w,_h,page == 0 ? (_help ? "EXIT" : "LATER") : "BACK");
        dc.setColor(0x777777,Graphics.COLOR_TRANSPARENT);
        dc.drawText(_w/2,_h*90/100,Graphics.FONT_XTINY,(page+1).format("%d")+" / 3",center);
    }
    (:testSupport)
    function layoutInfo() as Array {
        return [_first,_visible,_lines,_titles,_textW,_top,_bottom,_lineH,_titleH,_titleFont,_bodyFont,_contentH];
    }
}

class SetupGuideDelegate extends WatchUi.BehaviorDelegate {
    private var _view as SetupGuideView;
    function initialize(view as SetupGuideView) { BehaviorDelegate.initialize(); _view = view; }
    function onSelect() as Boolean {
        if (_view.advance()) { MainListMenu.show(WatchUi.SLIDE_RIGHT); }
        return true;
    }
    function onPreviousPage() as Boolean {
        if (_view.isChoice()) { choose(true); } else { _view.scroll(-1); }
        return true;
    }
    function onNextPage() as Boolean {
        if (_view.isChoice()) { choose(false); } else { _view.scroll(1); }
        return true;
    }
    function onBack() as Boolean {
        if (!_view.previous()) { MainListMenu.show(WatchUi.SLIDE_RIGHT); }
        return true;
    }
    private function choose(enabled as Boolean) as Void {
        if (_view.choosePasscode(enabled) && enabled) {
            var code = new PasscodeView(PC_MODE_SET,_view.method(:passcodeSaved));
            WatchUi.pushView(code,new PasscodeDelegate(code),WatchUi.SLIDE_LEFT);
        }
    }
}
