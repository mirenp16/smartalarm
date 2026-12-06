import Toybox.Lang;
import Toybox.WatchUi;

// Defaults affect only newly created alarms. Each saved alarm owns its switch.
class PasscodeSetupMenu extends WatchUi.Menu2 {
    function initialize() {
        Menu2.initialize({:title => "Passcode Setup"});
        addItem(new WatchUi.ToggleMenuItem("Default Passcodes", "New alarms only",
            :defaultPc, AlarmStore.defaultPasscodeOn(), null));
        addItem(new WatchUi.MenuItem("Change Passcode", null, :changeCode, null));
    }
}

class PasscodeSetupDelegate extends WatchUi.Menu2InputDelegate {
    function initialize() { Menu2InputDelegate.initialize(); }

    function onSelect(item as WatchUi.MenuItem) as Void {
        if (item.getId() == :defaultPc) {
            AlarmStore.setDefaultPasscodeOn((item as WatchUi.ToggleMenuItem).isEnabled());
        } else if (item.getId() == :changeCode) {
            var code = new PasscodeView(PC_MODE_SET, null);
            WatchUi.pushView(code, new PasscodeDelegate(code), WatchUi.SLIDE_LEFT);
        }
    }

    function onBack() as Void { WatchUi.popView(WatchUi.SLIDE_RIGHT); }
}
