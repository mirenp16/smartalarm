import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Test;

(:testSupport)
function guideTestBitmap() as Graphics.BufferedBitmap {
    var ref=Graphics.createBufferedBitmap({:width=>360,:height=>360,
        :palette=>[0x000000,0xFFFFFF,UI_GREEN,UI_RED,UI_BLUE,0xAAAAAA,0x777777,0x333333]});
    return ref.get() as Graphics.BufferedBitmap;
}

(:testSupport)
function readSetupIntro(view as SetupGuideView) as Void {
    var bitmap=guideTestBitmap();
    var dc=bitmap.getDc();
    view.onUpdate(dc);
    view.scroll(1000);
    view.onUpdate(dc);
    Test.assert(view.canLeavePage());
    Test.assert(!view.advance() && view.page == 1);
}

(:test)
function setupIntroRequiresScrollingBeforeNextOrLater(logger as Test.Logger) as Boolean {
    resetFixture();
    var bitmap=guideTestBitmap();
    var dc=bitmap.getDc();
    var view=new SetupGuideView(false);
    var delegate=new SetupGuideDelegate(view);
    // START and BACK cannot bypass an unread page, even before layout.
    Test.assert(!view.canLeavePage());
    delegate.onSelect(); delegate.onBack();
    Test.assert(view.page == 0 && !SetupGuide.completed());
    view.onUpdate(dc);
    var top=view.layoutInfo();
    Test.assert(top[0] == 0 && top[1] < top[2].size());
    view.scroll(1); view.onUpdate(dc);
    Test.assert(!view.canLeavePage());
    delegate.onSelect(); delegate.onBack();
    Test.assert(view.page == 0);
    view.scroll(1000);
    Test.assert(!view.canLeavePage()); // Scrolling alone is not a rendered page.
    view.onUpdate(dc);
    var end=view.layoutInfo();
    Test.assert(end[0]+end[1] == end[2].size());
    var endLines=end[2] as Array;
    Test.assert((endLines[endLines.size()-1] as String).equals("closing the app!"));
    Test.assert(view.canLeavePage() && !SetupGuide.completed());
    view.scroll(-1000); view.onUpdate(dc);
    Test.assert(view.canLeavePage()); // Reading is remembered on this visit.
    Test.assert(!view.advance() && view.page == 1);
    Test.assert(view.previous() && view.page == 0 && view.canLeavePage());
    var reopened=new SetupGuideView(false);
    Test.assert(!reopened.canLeavePage() && SetupGuide.shouldShow());
    return true;
}

(:test)
function setupNoChoicePersistsWithoutChangingSavedAlarms(logger as Test.Logger) as Boolean {
    resetFixture();
    AlarmStore.setPasscode("5678");
    var existing=AlarmStore.newAlarm();
    AlarmStore.addAlarm(existing);
    var view=new SetupGuideView(false);
    Test.assert(!view.choosePasscode(false));
    readSetupIntro(view);
    Test.assert(!view.advance() && view.page == 1); // START cannot skip the question.
    Test.assert(view.choosePasscode(false) && view.page == 2);
    Test.assert(!SetupGuide.completed()); // Saved only on DONE.
    Test.assert(view.advance()); // DONE saves and returns to the main menu.
    AlarmStore.invalidate();
    Test.assert(SetupGuide.completed() && !AlarmStore.defaultPasscodeOn());
    Test.assert(!AlarmStore.passcodeOn(AlarmStore.newAlarm()));
    Test.assert(AlarmStore.passcodeOn(AlarmStore.getAlarms()[0]));
    Test.assert(AlarmStore.passcodeOn({})); // Legacy saved-alarm fallback stays ON.
    Test.assert(AlarmStore.passcode().equals("5678"));
    Test.assert(SetupGuide.text(2,false).find("Master Code") == null);
    return true;
}

(:test)
function setupYesRequiresSavedCodeBeforeEnabling(logger as Test.Logger) as Boolean {
    resetFixture();
    AlarmStore.setDefaultPasscodeOn(false);
    var view=new SetupGuideView(false);
    readSetupIntro(view);
    Test.assert(view.choosePasscode(true));
    Test.assert(view.page == 1 && !SetupGuide.completed());
    var cancelled=new PasscodeView(PC_MODE_SET,view.method(:passcodeSaved));
    Test.assert(cancelled.back());
    Test.assert(!cancelled.isSaved() && !SetupGuide.completed());
    Test.assert(!AlarmStore.defaultPasscodeOn());
    Test.assert(view.choosePasscode(true));
    var code=new PasscodeView(PC_MODE_SET,view.method(:passcodeSaved));
    var digits=[4,2,6,8];
    for (var i=0;i<digits.size();i++) {
        code.bump(digits[i]);
        Test.assert(code.advance() == (i == 3 ? PC_DONE : PC_CONTINUE));
    }
    Test.assert(code.isSaved() && AlarmStore.passcode().equals("4268"));
    Test.assert(!SetupGuide.completed());
    // The delegate runs this callback after popping the saved-code screen.
    var callback=code.onOk;
    Test.assert(callback != null);
    callback.invoke();
    Test.assert(view.page == 2 && !SetupGuide.completed());
    Test.assert(view.advance());
    Test.assert(SetupGuide.completed());
    AlarmStore.invalidate();
    Test.assert(AlarmStore.defaultPasscodeOn());
    Test.assert(AlarmStore.passcodeOn(AlarmStore.newAlarm()));
    Test.assert(SetupGuide.text(2,false).find("Master Code: "+MASTER_PASSCODE) != null);
    return true;
}

(:test)
function setupDoesNotDelaySessionRecovery(logger as Test.Logger) as Boolean {
    resetFixture();
    Test.assert(SetupGuide.shouldShow());
    var a=AlarmStore.newAlarm();
    AlarmStore.addAlarm(a);
    var id=AlarmStore.id(a);
    AlarmStore.setRinging(id);
    Test.assert(!SetupGuide.shouldShow());
    AlarmStore.setRinging(null);
    AlarmStore.scheduleSnooze(id,AlarmClock.now().value()+300);
    Test.assert(!SetupGuide.shouldShow());
    AlarmStore.clearSnooze();
    Test.assert(SetupGuide.shouldShow());
    SetupGuide.finish(false);
    Test.assert(!SetupGuide.shouldShow());
    return true;
}

(:test)
function setupBackNavigationDoesNotSaveAnAnswer(logger as Test.Logger) as Boolean {
    resetFixture();
    var view=new SetupGuideView(false);
    Test.assert(!view.previous());
    readSetupIntro(view);
    Test.assert(view.choosePasscode(true));
    Test.assert(view.previous() && view.page == 0);
    view.passcodeSaved(); // A cancelled/old callback cannot finish a different page.
    Test.assert(!SetupGuide.completed() && AlarmStore.defaultPasscodeOn());
    Test.assert(!view.previous());
    // Answering, then backing out of All Set, saves nothing either.
    view.advance();
    Test.assert(view.choosePasscode(false) && view.page == 2);
    Test.assert(view.previous() && view.page == 1);
    Test.assert(view.previous() && view.page == 0);
    Test.assert(!view.previous());
    Test.assert(!SetupGuide.completed() && AlarmStore.defaultPasscodeOn());
    // Changing the answer on the way back is what gets saved.
    view.advance();
    view.choosePasscode(false);
    view.previous();
    Test.assert(view.choosePasscode(true));
    view.passcodeSaved();
    Test.assert(view.page == 2 && view.advance());
    AlarmStore.invalidate();
    Test.assert(SetupGuide.completed() && AlarmStore.defaultPasscodeOn());
    return true;
}

(:test)
function helpFitsMeasured265SLayoutAndScrollsToEnd(logger as Test.Logger) as Boolean {
    resetFixture();
    var bitmap=guideTestBitmap();
    var dc=bitmap.getDc();
    var view=new SetupGuideView(true);
    for (var p=0;p<3;p++) {
        view.onUpdate(dc);
        var info=view.layoutInfo();
        var lines=info[2] as Array;
        var titles=info[3] as Array;
        var count=lines.size();
        Test.assert(info[0] == 0 && info[1] >= 1);
        Test.assert(info[5]+info[1]*info[7] <= info[6]);
        Test.assert(36+info[3].size()*info[8] < info[5]);
        for (var l=0;l<count;l++) {
            Test.assert(dc.getTextWidthInPixels(lines[l],info[10]) <= info[4]);
        }
        for (var t=0;t<titles.size();t++) {
            Test.assert(dc.getTextWidthInPixels(titles[t],info[9]) <= info[4]);
        }
        Test.assert(!view.choosePasscode(false)); // Help cannot alter preferences.
        view.scroll(-1000);
        Test.assert(view.layoutInfo()[0] == 0);
        view.scroll(1); view.onUpdate(dc); // Both arrows are rendered mid-page.
        Test.assert(view.layoutInfo()[0] == 1);
        view.scroll(1000); view.onUpdate(dc);
        var end=view.layoutInfo();
        Test.assert(count > info[1] && end[0]+end[1] == count);
        Test.assert(view.advance() == (p == 2));
    }
    Test.assert(!SetupGuide.completed() && AlarmStore.defaultPasscodeOn());
    Test.assert(SetupGuide.text(2,true).find("Default code") == null);
    Test.assert(SetupGuide.text(2,true).find("OPTIONAL") == null);
    return true;
}

(:test)
function setupLayoutFitsCompactQuestionAndScrollablePages(logger as Test.Logger) as Boolean {
    resetFixture();
    var bitmap=guideTestBitmap();
    var dc=bitmap.getDc();
    for (var choice=0;choice<2;choice++) {
        var view=new SetupGuideView(false);
        for (var p=0;p<3;p++) {
            view.onUpdate(dc);
            var info=view.layoutInfo();
            var lines=info[2] as Array;
            logger.debug("Setup page "+p+": height "+info[11]+" / "+(info[6]-info[5])+", rows "+info[2].size());
            Test.assert(info[0] == 0);
            if (p != 1) {
                Test.assert(info[1] < info[2].size());
                Test.assert(info[5]+info[1]*info[7] <= info[6]);
            } else {
                Test.assert(info[1] == info[2].size());
                Test.assert(info[11] <= info[6]-info[5]);
            }
            Test.assert(36+info[3].size()*info[8] < info[5]);
            for (var l=0;l<lines.size();l++) {
                Test.assert(dc.getTextWidthInPixels(lines[l],info[10]) <= info[4]);
            }
            if (p == 0) { readSetupIntro(view); }
            else {
                view.scroll(1000);
                view.onUpdate(dc);
                var end=view.layoutInfo();
                if (p == 1) { Test.assert(end[0] == 0); }
                else { Test.assert(end[0]+end[1] == lines.size()); }
            }
            if (p == 1) {
                view.choosePasscode(choice == 1);
                if (choice == 1) { view.passcodeSaved(); }
            }
        }
    }
    resetFixture(); // Leave only this app's test storage clean for manual preview.
    return true;
}
