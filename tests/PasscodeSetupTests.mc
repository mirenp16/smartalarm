import Toybox.Lang;
import Toybox.Test;
import Toybox.WatchUi;

(:test)
function passcodeDefaultSwitchPersistsWithoutChangingSavedAlarms(logger as Test.Logger) as Boolean {
    resetFixture();
    // Start with the setup NO answer and two saved alarms with different overrides.
    SetupGuide.finish(false);
    AlarmStore.setPasscode("5678");
    var off=AlarmStore.newAlarm();
    AlarmStore.addAlarm(off);
    var on=AlarmStore.newAlarm();
    on.put("pc",true);
    AlarmStore.addAlarm(on);
    var delegate=new PasscodeSetupDelegate();
    for (var choice=0;choice<2;choice++) {
        var enabled=choice == 0;
        var menu=new PasscodeSetupMenu();
        var idx=menu.findItemById(:defaultPc);
        Test.assert(idx != null && idx >= 0);
        var toggle=menu.getItem(idx) as WatchUi.ToggleMenuItem;
        Test.assert(toggle.isEnabled() == !enabled);
        Test.assert(menu.findItemById(:changeCode) >= 0);
        // Native Menu2 toggles the item before dispatching onSelect.
        delegate.onSelect(new WatchUi.ToggleMenuItem("Default Passcodes", null,
            :defaultPc,enabled,null));
        AlarmStore.invalidate();
        Test.assert(AlarmStore.defaultPasscodeOn() == enabled);
        Test.assert(AlarmStore.passcodeOn(AlarmStore.newAlarm()) == enabled);
        Test.assert(!AlarmStore.passcodeOn(AlarmStore.getAlarms()[0]));
        Test.assert(AlarmStore.passcodeOn(AlarmStore.getAlarms()[1]));
        Test.assert(AlarmStore.passcode().equals("5678") && SetupGuide.completed());
    }
    resetFixture();
    return true;
}
