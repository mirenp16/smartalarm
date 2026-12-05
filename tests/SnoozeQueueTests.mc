import Toybox.Application;
import Toybox.Lang;
import Toybox.Test;

(:test)
function overlappingSnoozesSurviveRestartAndRingInOrder(logger as Test.Logger) as Boolean {
    resetFixture();
    var now=utc(2026,12,5,6,0);
    AlarmClock.setTestTime(now,0);
    var first=repeatAlarm(6,0,DAYS_ALL);
    var second=repeatAlarm(6,1,DAYS_ALL);
    first.put("win",0); second.put("win",0);
    var firstId=AlarmStore.id(first);
    var secondId=AlarmStore.id(second);
    Test.assert(AlarmEngine.evaluate(now) == firstId);
    AlarmStore.beginRing(firstId);
    AlarmStore.scheduleSnooze(firstId,now+300);
    AlarmStore.setRinging(null);
    AlarmClock.setTestTime(now+60,0);
    Test.assert(AlarmEngine.evaluate(now+60) == secondId);
    AlarmStore.beginRing(secondId);
    AlarmStore.scheduleSnooze(secondId,now+600);
    AlarmStore.setRinging(null);
    AlarmStore.invalidate();
    AlarmStore.startActiveSession();
    Test.assert(AlarmStore.validSnoozeId() == firstId);
    Test.assert(AlarmStore.snoozeUntil() == now+300);
    AlarmClock.setTestTime(now+300,0);
    Test.assert(AlarmEngine.evaluate(now+300) == firstId);
    AlarmStore.beginRing(firstId);
    AlarmStore.setRinging(null);
    Test.assert(AlarmStore.validSnoozeId() == secondId);
    AlarmClock.setTestTime(now+600,0);
    Test.assert(AlarmEngine.evaluate(now+600) == secondId);
    AlarmStore.beginRing(secondId);
    AlarmStore.setRinging(null);
    Test.assert(AlarmStore.validSnoozeId() == null);
    return true;
}

(:test)
function dismissingBackupPreservesAnotherAlarmsSnooze(logger as Test.Logger) as Boolean {
    resetFixture();
    var now=utc(2026,12,5,6,0);
    AlarmClock.setTestTime(now,0);
    var first=repeatAlarm(6,0,DAYS_ALL);
    var backup=repeatAlarm(6,1,DAYS_ALL);
    first.put("win",0); backup.put("win",0);
    var id=AlarmStore.id(first);
    Test.assert(AlarmEngine.evaluate(now) == id);
    AlarmStore.beginRing(id);
    AlarmStore.incSnooze(id);
    AlarmStore.scheduleSnooze(id,now+600);
    AlarmStore.setRinging(null);
    AlarmClock.setTestTime(now+60,0);
    Test.assert(AlarmEngine.evaluate(now+60) == AlarmStore.id(backup));
    AlarmStore.beginRing(AlarmStore.id(backup));
    AlarmStore.dismissRinging();
    Test.assert(AlarmStore.ringingId() == null);
    Test.assert(AlarmStore.validSnoozeId() == id && AlarmStore.snoozeUntil() == now+600);
    Test.assert(AlarmStore.snoozeCount(id) == 1);
    Test.assert(AlarmEngine.secsUntilNextTarget(now+60) == 540);
    AlarmClock.setTestTime(now+600,0);
    Test.assert(AlarmEngine.evaluate(now+600) == id);
    return true;
}

(:test)
function snoozeDeletionReschedulingAndExitAreIsolated(logger as Test.Logger) as Boolean {
    resetFixture();
    var now=utc(2026,12,5,6,0);
    AlarmClock.setTestTime(now,0);
    var first=repeatAlarm(6,0,DAYS_ALL);
    var second=repeatAlarm(6,1,DAYS_ALL);
    var third=repeatAlarm(6,2,DAYS_ALL);
    AlarmStore.scheduleSnooze(AlarmStore.id(first),now+300);
    AlarmStore.scheduleSnooze(AlarmStore.id(second),now+300);
    AlarmStore.scheduleSnooze(AlarmStore.id(third),now+600);
    Test.assert(AlarmStore.validSnoozeId() == AlarmStore.id(first)); // Equal deadlines have a stable order.
    AlarmStore.deleteAlarm(0);
    Test.assert(AlarmStore.validSnoozeId() == AlarmStore.id(second));
    AlarmStore.armForNextOccurrence(second,true);
    Test.assert(AlarmStore.validSnoozeId() == AlarmStore.id(third));
    AlarmStore.clearSessionState();
    AlarmStore.invalidate();
    Test.assert(AlarmStore.validSnoozeId() == null);
    AlarmStore.scheduleSnooze(999999,now+300);
    Test.assert(AlarmStore.validSnoozeId() == null); // Deleted alarms cannot be queued.
    return true;
}

(:test)
function legacySnoozeImportsOnceAndKeepsLaterSnoozes(logger as Test.Logger) as Boolean {
    resetFixture();
    var now=utc(2026,12,5,6,0);
    AlarmClock.setTestTime(now,0);
    var first=repeatAlarm(6,0,DAYS_ALL);
    var second=repeatAlarm(6,1,DAYS_ALL);
    // Existing installations have no queue key, only the old single slot.
    Application.Storage.setValue(KEY_SNOOZES,null);
    Application.Storage.setValue(KEY_SNOOZE_ID,AlarmStore.id(first));
    Application.Storage.setValue(KEY_SNOOZE_UNTIL,now+300);
    AlarmStore.invalidate();
    Test.assert(AlarmStore.validSnoozeId() == AlarmStore.id(first));
    AlarmStore.scheduleSnooze(AlarmStore.id(second),now+600);
    AlarmStore.clearSnoozeFor(AlarmStore.id(first));
    AlarmStore.invalidate();
    Test.assert(AlarmStore.validSnoozeId() == AlarmStore.id(second));
    AlarmStore.clearSnooze();
    AlarmStore.invalidate();
    Test.assert(AlarmStore.validSnoozeId() == null); // Old slot must never resurrect.
    return true;
}

(:test)
function snoozeRecoveryExpiresOnlyOldEntriesAndDoesNotRearmPendingOnes(logger as Test.Logger) as Boolean {
    resetFixture();
    var now=utc(2026,12,5,5,40);
    AlarmClock.setTestTime(now,0);
    var expired=repeatAlarm(5,0,DAYS_ALL);
    var first=repeatAlarm(6,0,DAYS_ALL);
    var second=repeatAlarm(6,1,DAYS_ALL);
    AlarmStore.markOccurrence(AlarmStore.id(first),now+1200);
    AlarmStore.markOccurrence(AlarmStore.id(second),now+1260);
    AlarmStore.scheduleSnooze(AlarmStore.id(expired),now-901);
    AlarmStore.scheduleSnooze(AlarmStore.id(first),now+300);
    AlarmStore.scheduleSnooze(AlarmStore.id(second),now+600);
    AlarmStore.invalidate();
    AlarmStore.startActiveSession();
    Test.assert(!AlarmStore.hasSnooze(AlarmStore.id(expired)));
    Test.assert(AlarmStore.validSnoozeId() == AlarmStore.id(first));
    Test.assert(AlarmStore.hasSnooze(AlarmStore.id(second)));
    Test.assert(AlarmStore.occurrenceDone(AlarmStore.id(first),now+1200));
    Test.assert(AlarmStore.occurrenceDone(AlarmStore.id(second),now+1260));
    Test.assert(!AlarmStore.deadlineOnly(AlarmStore.id(second),now+1260));
    return true;
}

(:test)
function fullCapacitySnoozeQueueKeepsEveryAlarm(logger as Test.Logger) as Boolean {
    resetFixture();
    var now=utc(2026,12,5,6,0);
    AlarmClock.setTestTime(now,0);
    var ids=[];
    for (var i=0;i<MAX_ALARMS;i++) {
        var a=AlarmStore.newAlarm();
        AlarmStore.addAlarm(a);
        ids.add(AlarmStore.id(a));
        AlarmStore.scheduleSnooze(AlarmStore.id(a),now+300+i*15);
    }
    AlarmStore.invalidate();
    for (var i=0;i<ids.size();i++) {
        Test.assert(AlarmStore.validSnoozeId() == ids[i]);
        Test.assert(AlarmEngine.secsUntilNextTarget(now) == 300+i*15);
        AlarmStore.clearSnoozeFor(ids[i]);
    }
    Test.assert(AlarmStore.validSnoozeId() == null);
    resetFixture();
    return true;
}
