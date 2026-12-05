import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Test;

(:test)
function windowPickerDescriptionFitsMeasuredDeviceFonts(logger as Test.Logger) as Boolean {
    resetFixture();
    // Alert icons need a native-color target, not the 8-color guide fixture.
    var ref=Graphics.createBufferedBitmap({:width=>360,:height=>360});
    var bitmap=ref.get() as Graphics.BufferedBitmap;
    var dc=bitmap.getDc();
    var desc="Select how far ahead of your set time the app should look for light sleep to wake you up gently";
    var options=[];
    for (var i=0;i<WINDOW_OPTIONS.size();i++) {
        options.add([WINDOW_OPTIONS[i],WINDOW_OPTIONS[i].format("%d")+" Minutes",desc]);
    }
    var view=new ChoiceView("Sleep Cycle Window","win",options,45,AlarmStore.newAlarm());
    for (var i=0;i<options.size();i++) {
        view.onUpdate(dc);
        var layout=view.layoutInfo(dc);
        var lines=layout[0] as Array;
        var font=layout[1] as Graphics.FontType;
        Test.assert(lines.size() > 1);
        Test.assert(layout[2] >= dc.getFontHeight(font));
        Test.assert(layout[3] >= 90+dc.getFontHeight(Graphics.FONT_SMALL)/2+6);
        Test.assert(layout[3]+lines.size()*layout[2] <= layout[4]);
        for (var j=0;j<lines.size();j++) {
            Test.assert(dc.getTextWidthInPixels(lines[j],font) <= 360*64/100);
        }
        Test.assert(43+dc.getFontHeight(Ui.headingFont(24))/2 < 90-dc.getFontHeight(Graphics.FONT_SMALL)/2);
        view.move(1);
    }
    // Alert options still draw their icons without a description.
    var alert=new ChoiceView("Alert","mode",[[MODE_VIBE,"Vibrate Only",""]],MODE_VIBE,AlarmStore.newAlarm());
    alert.onUpdate(dc);
    resetFixture();
    return true;
}

(:test)
function messagesFitMeasuredRowsAndLongNoticesReachTheirEnd(logger as Test.Logger) as Boolean {
    resetFixture();
    var bitmap=guideTestBitmap();
    var dc=bitmap.getDc();
    var messages=[
        "Max number of saved alarms reached. Delete saved alarms to add more!",
        "Set \"Alert\" to|'Sound Only' or|'Sound + Vibrate'|first!",
        "This watch exposes no alarm tones"
    ];
    var long="";
    for (var i=0;i<15;i++) { long+="Line "+i+"|"; }
    messages.add(long+"Last line");
    for (var i=0;i<messages.size();i++) {
        var view=new MessageView(messages[i]);
        view.onUpdate(dc);
        var info=view.layoutInfo();
        var lines=info[2] as Array;
        var font=info[7] as Graphics.FontType;
        Test.assert(info[6] >= dc.getFontHeight(font));
        Test.assert(info[1]*info[6] <= info[5]-info[4]);
        for (var j=0;j<lines.size();j++) {
            Test.assert(dc.getTextWidthInPixels(lines[j],font) <= info[3]);
        }
        view.scroll(-1000);
        Test.assert(view.layoutInfo()[0] == 0);
        view.scroll(1); view.onUpdate(dc);
        view.scroll(1000); view.onUpdate(dc);
        var end=view.layoutInfo();
        Test.assert(end[0]+end[1] == lines.size());
        if (i == messages.size()-1) {
            Test.assert(lines.size() == 16 && end[0] > 0);
            Test.assert((lines[15] as String).equals("Last line"));
        }
    }
    return true;
}

(:test)
function ringingRowsFitAndShowCompleteDismissalHints(logger as Test.Logger) as Boolean {
    resetFixture();
    AlarmClock.setTestTime(utc(2026,12,6,23,59),0);
    var a=AlarmStore.newAlarm();
    a.put("label","Medication");
    AlarmStore.addAlarm(a);
    AlarmStore.beginRing(AlarmStore.id(a));
    var bitmap=guideTestBitmap();
    var dc=bitmap.getDc();
    var view=new RingingView();
    view.onLayout(dc);
    for (var state=0;state<3;state++) {
        if (state == 1) { view.revealControls(); }
        if (state == 2) { view.armAwake(); }
        view.onUpdate(dc);
        var rows=view.layoutInfo(dc);
        Test.assert(state == 0 ? rows.size() == 3 : rows.size() > 3);
        var bottom=0;
        var hint="";
        for (var i=0;i<rows.size();i++) {
            var row=rows[i] as Array;
            var font=row[1] as Graphics.FontType;
            Test.assert(row[2] >= bottom);
            bottom=row[2]+dc.getFontHeight(font);
            Test.assert(bottom <= 360*86/100);
            Test.assert(dc.getTextWidthInPixels(row[0],font) <= 360*78/100);
            if (i >= 3) {
                Test.assert(dc.getTextWidthInPixels(row[0],font) <= 360*62/100);
                hint+=(i == 3 ? "" : " ")+row[0];
            }
        }
        if (state == 1) { Test.assert(hint.equals("Press BACK and then UP: I'm Awake!")); }
        if (state == 2) { Test.assert(hint.equals("Press UP: I'm Awake!")); }
    }
    resetFixture();
    return true;
}
