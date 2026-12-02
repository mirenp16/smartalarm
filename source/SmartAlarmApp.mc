// SmartAlarmApp.mc
// Application entry point. There is no background service: alarms only ring while
// you are inside Active Alarm Mode (a foreground screen you enter at bedtime).
// The home screen is the native-style alarm list.

import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

class SmartAlarmApp extends Application.AppBase {

    function initialize() {
        AppBase.initialize();
    }

    function onStart(state as Dictionary?) as Void {
        // Start from persistent storage rather than any stale in-memory cache.
        AlarmStore.invalidate();

        // Migrate legacy per-day flags before any occurrence checks.
        AlarmStore.ensureState();

        // If the app was killed while an alarm was ringing, that "ringing" flag
        // survives in storage. Without this the app would open straight into the
        // ringing screen for an alarm that was due hours ago.
        AlarmStore.clearStaleRing();
    }

    function getInitialView() as [WatchUi.Views] or [WatchUi.Views, WatchUi.InputDelegates] {
        if (SetupGuide.shouldShow()) {
            var guide = new SetupGuideView(false);
            return [guide,new SetupGuideDelegate(guide)];
        }
        var menu = new MainListMenu();
        return [menu, new MainListDelegate()];
    }
}
