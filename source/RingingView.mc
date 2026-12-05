// RingingView.mc
// Shown when an alarm fires (foreground only can vibrate/beep). Alerts on a timer.
//
// Controls (nothing dismisses by accident):
//   START            -> Snooze              (red)
//   BACK, then UP    -> "I'm Awake!"         (green)  -- same deliberate combo as
//                                                        exiting Active Alarm mode
//   anything else    -> ignored (keeps vibrating)
//
// When snoozes run out, only BACK-then-UP ("I'm Awake!") stops it.

import Toybox.Attention;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.Timer;
import Toybox.WatchUi;

class RingingView extends WatchUi.View {

    private var _timer as Timer.Timer?;
    private var _alarm as Dictionary?;
    private var _awakeArmed as Boolean = false;
    private var _armSecs as Number = 0;
    private var _controlsSecs as Number = -100;   // when controls were last revealed
    private var _w as Number = 360;
    private var _h as Number = 360;
    private var _cx as Number = 180;

    function initialize() {
        View.initialize();
        var id = AlarmStore.ringingId();
        if (id != null) {
            var found = AlarmStore.findById(id);
            _alarm = found[1];
        }
    }

    function onLayout(dc as Graphics.Dc) as Void {
        _w = dc.getWidth();  _h = dc.getHeight();
        _cx = _w / 2;
    }

    function onShow() as Void {
        if (_timer == null) {
            alert();
            _timer = new Timer.Timer();
            _timer.start(method(:onTick), 3000, true);
        }
    }

    // NOTE: deliberately does NOT stop the alert timer. The passcode screen is
    // pushed on top of this view, and the alarm must keep sounding while the user
    // types the code - stopping here made it fall silent. The timer is stopped
    // explicitly in close() instead.
    function onHide() as Void { }

    function onTick() as Void {
        var armAge = AlarmClock.now().value() - _armSecs;
        if (_awakeArmed && (armAge < 0 || armAge > EXIT_ARM_SECS)) {
            _awakeArmed = false;
        }
        alert();
        WatchUi.requestUpdate();
    }

    // Plays one pass of the alert. The repeating timer calls this over and over,
    // so the ringtone loops continuously until you snooze or wake.
    function alert() as Void {
        var mode = (_alarm != null) ? AlarmStore.mode(_alarm) : DEFAULT_ALERT_MODE;
        if (mode == MODE_BOTH || mode == MODE_SOUND) {
            var tone = (_alarm != null) ? AlarmStore.ringtone(_alarm) : DEFAULT_RINGTONE;
            Ringtone.play(tone);
        }
        if (mode == MODE_BOTH || mode == MODE_VIBE) {
            try {
                Attention.vibrate([new Attention.VibeProfile(100, 1500)]);
            } catch (e) {
            }
        }
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();

        var rows = textRows(dc);
        for (var i = 0; i < rows.size(); i++) {
            var row = rows[i] as Array;
            dc.setColor(row[3], Graphics.COLOR_TRANSPARENT);
            dc.drawText(_cx, row[2], row[1], row[0], Graphics.TEXT_JUSTIFY_CENTER);
        }

        // Controls stay hidden until a button is pressed, so the alarm just rings.
        if (controlsVisible()) {
            if (!snoozeExhausted()) { Ui.at(dc, _w, _h, UI_DEG_START, UI_RED, "Snooze"); }
            Ui.at(dc, _w, _h, UI_DEG_BACK, UI_GREEN, "BACK");
            Ui.at(dc, _w, _h, UI_DEG_UP, UI_GREEN, "UP");
        }
    }

    // Lay out every row using the device's measured font height. Native LARGE
    // is 58px on the 265S; fixed 36-38px gaps overlapped the label and status.
    // The dismissal hint likewise needs full rows, without a two-line cutoff.
    private function textRows(dc as Graphics.Dc) as Array {
        var label = (_alarm != null) ? AlarmStore.label(_alarm) : "Alarm";
        var now = Gregorian.info(AlarmClock.now(), Time.FORMAT_SHORT);
        var labelFont = Ui.headingFont(30);
        var rows = [];
        var y = _h * 20 / 100;
        rows.add([label,labelFont,y,Graphics.COLOR_WHITE]);
        y += dc.getFontHeight(labelFont)+8;
        rows.add([Fmt.time12(now.hour,now.min),Graphics.FONT_LARGE,y,Graphics.COLOR_WHITE]);
        y += dc.getFontHeight(Graphics.FONT_LARGE)+8;
        var left = maxSn() - snoozeCount();
        var info;
        if (maxSn() == 0) {
            info = "Snooze disabled";        // user chose 0 max snoozes
        } else if (snoozeExhausted()) {
            info = "No snoozes left";
        } else {
            info = left.format("%d") + (left == 1 ? " snooze left" : " snoozes left");
        }
        rows.add([info,Graphics.FONT_XTINY,y,0xAAAAAA]);
        y += dc.getFontHeight(Graphics.FONT_XTINY)+14;
        if (controlsVisible()) {
            var font = Ui.bodyFont(22);
            var msg = _awakeArmed ? "Press UP: I'm Awake!" : "Press BACK and then UP: I'm Awake!";
            var lines = ChoiceView.wrap(dc,msg,font,_w*62/100);
            for (var i = 0; i < lines.size(); i++) {
                rows.add([lines[i],font,y,_awakeArmed ? UI_GREEN : 0xCCCCCC]);
                y += dc.getFontHeight(font)+2;
            }
        }
        return rows;
    }

    (:testSupport)
    function layoutInfo(dc as Graphics.Dc) as Array { return textRows(dc); }

    // ── State ────────────────────────────────────────────────────────────────

    function snoozeCount() as Number {
        var id = AlarmStore.ringingId();
        return (id != null) ? AlarmStore.snoozeCount(id) : 0;
    }
    function maxSn() as Number {
        return (_alarm != null) ? AlarmStore.maxSnoozeOf(_alarm) : DEFAULT_MAX_SNOOZE;
    }
    function snLen() as Number {
        return (_alarm != null) ? AlarmStore.snoozeLen(_alarm) : DEFAULT_SNOOZE_MINUTES;
    }
    function snoozeExhausted() as Boolean { return snoozeCount() >= maxSn(); }

    // Controls appear for a few seconds after any button press.
    function revealControls() as Void {
        _controlsSecs = AlarmClock.now().value();
        WatchUi.requestUpdate();
    }
    function controlsVisible() as Boolean {
        var age = AlarmClock.now().value() - _controlsSecs;
        return age >= 0 && age <= 8;
    }

    // BACK arms "I'm Awake". It must be followed IMMEDIATELY by UP - pressing
    // anything else disarms it, so you can't dismiss the alarm by accident.
    function armAwake() as Void {
        _awakeArmed = true;
        _armSecs = AlarmClock.now().value();
        revealControls();
    }
    function disarmAwake() as Void {
        _awakeArmed = false;
        revealControls();
    }
    function awakeReady() as Boolean {
        if (!_awakeArmed) { return false; }
        var age = AlarmClock.now().value() - _armSecs;
        return age >= 0 && age <= EXIT_ARM_SECS;
    }

    function stopTimer() as Void {
        if (_timer != null) { _timer.stop(); _timer = null; }
    }

    // ── Actions ──────────────────────────────────────────────────────────────

    function doSnooze() as Void {
        var id = AlarmStore.ringingId();
        if (id == null) { close(); return; }

        // The base occurrence was consumed by beginRing. Only the snooze
        // deadline and count change here, including across midnight.
        if (snoozeExhausted()) { return; }
        AlarmStore.incSnooze(id);
        var until = AlarmClock.now().value() + snLen() * 60;
        AlarmStore.scheduleSnooze(id, until);
        AlarmStore.setRinging(null);
        close();
    }

    // "I'm Awake!" - if this alarm requires a passcode, prove it first.
    function doAwake() as Void {
        if (_alarm != null && AlarmStore.passcodeOn(_alarm)) {
            var pv = new PasscodeView(PC_MODE_ENTER, method(:finishAwake));
            WatchUi.pushView(pv, new PasscodeDelegate(pv), WatchUi.SLIDE_UP);
            return;
        }
        finishAwake();
    }

    function finishAwake() as Void {
        AlarmStore.dismissRinging(); // Other alarms' pending snoozes survive.

        // Keep nearby backups and overdue alarms inside their grace period
        // active. Tomorrow's repeat should not keep the app open all day.
        var nextSecs = AlarmEngine.secsUntilNextTarget(AlarmClock.now().value());
        if (nextSecs < 0 || nextSecs > KEEP_ACTIVE_WITHIN_SECS) {
            BedsideView.exitRequested = true;
        }
        close();
    }

    private function close() as Void {
        stopTimer();
        WatchUi.popView(WatchUi.SLIDE_DOWN);
    }
}

class RingingDelegate extends WatchUi.BehaviorDelegate {

    private var _view as RingingView;

    function initialize(view as RingingView) {
        BehaviorDelegate.initialize();
        _view = view;
    }

    // First press just reveals the controls; a second START then snoozes.
    // Either way it breaks a pending BACK->UP sequence.
    function onSelect() as Boolean {
        if (_view.controlsVisible()) {
            _view.disarmAwake();
            _view.doSnooze();
        } else {
            _view.disarmAwake();
        }
        return true;
    }

    // BACK arms "I'm Awake"; UP completes it only if BACK came immediately before.
    function onBack() as Boolean { _view.armAwake(); return true; }
    function onPreviousPage() as Boolean {
        if (_view.awakeReady()) {
            _view.doAwake();
        } else {
            _view.disarmAwake();
        }
        return true;
    }

    // Everything else keeps it ringing and breaks the sequence.
    function onNextPage() as Boolean { _view.disarmAwake(); return true; }
    function onTap(evt as WatchUi.ClickEvent) as Boolean { _view.disarmAwake(); return true; }
}
