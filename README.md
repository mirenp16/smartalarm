# Smart Alarm for Garmin Forerunner 265S

A Connect IQ app designed specifically to wake you from sleep, with a
configurable wake window, repeating schedules, snooze, and passcode dismissal.
It uses heart-rate trends and recent steps to look for a wake opportunity while
keeping your selected time as the deadline. It is not intended for general
reminders or other daytime alarms.

## Set an alarm

First launch shows three setup screens: Active Alarm Mode, your passcode
choice, and All Set. Scroll to the bottom of the first screen to unlock NEXT
and LATER. UP chooses YES and DOWN chooses NO beside the highlighted
button cues. YES opens code entry and selects passcodes ON by default for new
alarms; NO selects OFF. All Set shows your answer, and the default is saved
only when you press **DONE**. Existing alarms keep their settings. Choosing
**LATER** on the first screen, or going back and leaving before DONE, saves
nothing, so setup appears again on the next launch. A code you enter after YES
is saved straight away.
All Set is scrollable and explains the default for new alarms.
The main menu's **Help** entry contains three detailed, scrollable pages.

1. Choose **Add Alarm**, set the time and options, then **Save**.
2. For an existing alarm, change its settings and choose **Done** or press BACK
   to save.
3. Before bed, make sure your alarm is **ON**. Enable Garmin **Sleep Mode**
   with **Touch OFF** to help prevent accidental palm gestures from closing the app.
4. Then open **Active Alarm Mode** and leave it running overnight.

Set Sleep Mode and Touch on the watch; the app does not change these settings.

**The app has no background alarm service.** Closing it or shutting down the
watch stops alarm checks. Use a native Garmin backup alarm while validating it.

For a **6:00 am alarm with a 45-minute window**, early ringing is allowed from
**5:15 am**. Recent walking, sustained elevated heart rate, or a qualifying sleep
score can trigger it within that window. Otherwise, the initial ring is due at
**6:00**, even without sensor data or a completed warm-up.

Checks normally run every 15 seconds near the alarm, so ringing can be delayed
by up to one normal timer tick. Snoozing starts a separate delay that can end
after the original alarm time.

## Controls and settings

| Setting or action | Options or behavior |
|---|---|
| Sleep Cycle Window | 30, 45, 60, or 75 minutes; default 45 |
| Repeat | Once, Daily, Mon–Thu (4x10), Weekdays, Weekend, or Custom |
| Alert | Vibrate Only (default), Sound Only, or Sound + Vibrate |
| Snooze Length | 1, 3, 5, 10, or 15 minutes; default 5 |
| Max Snoozes | 0, 1, 2, 3, 4, 5, or 10; default 3; 0 disables snooze |
| Saved alarms | Up to 20 |
| Snooze while ringing | Press START to reveal controls, then START again |
| Dismiss or exit Active Alarm Mode | BACK then UP; enter the passcode if enabled |
| Passcode entry | UP/DOWN changes a digit; START advances or submits |
| Passcode Setup → New Alarms | ON/OFF in Passcode Setup; applies to new alarms only |
| Default passcode | `0000`; change it in Passcode Setup |
| Recovery code | `1234`; shown and prefilled after five wrong attempts |

Your setup choice sets the passcode default for new alarms. Change it later in
**Passcode Setup → New Alarms**; the switch saves immediately. Use
**Change Passcode** in that menu to change the shared code. Existing alarms keep
their settings, and each alarm can override the default in its settings.
Passcodes provide wake-up friction, not security.
The alarm keeps alerting during dismissal code entry. An exit code prompt also
continues checking for due alarms. A backup alarm within two hours keeps Active
Alarm Mode open after dismissal.

Preview your ringtone and verify sound and vibration on the watch before relying
on them; device settings can affect alerts.

## Alarm lifecycle

A repeating alarm remains **ON** for its scheduled days. A Once alarm switches
**OFF** when it rings; turn Status ON and save to schedule it again.

Snooze delays the next ring by your chosen interval. Each alarm keeps its own
pending snooze; dismissing or snoozing a different alarm preserves it. Pending
snoozes are served in deadline order. Dismissal completes the scheduled occurrence. If you want to sleep until the original set time, reopen
Active Alarm Mode before that time to rearm a dismissed repeating alarm. It then
waits for the set time. At or after that time, reopening leaves the occurrence
completed and uses the next scheduled repeat. Pending snooze and ringing
recovery take priority.

## Interruptions and clock changes

After an interruption, reopen Active Alarm Mode. It can resume ringing within
15 minutes of the ring start and a pending snooze up to 15 minutes after its
deadline. Older recovery state is discarded. Confirming an exit cancels pending
ringing and snooze, but keeps saved alarm settings.

Wake windows can cross midnight: a Thursday 12:30 am alarm with a 45-minute
window can ring from Wednesday 11:45 pm. Dismissal normally completes that
scheduled occurrence across midnight and restarts; explicit rearming before
the target follows the rule above. Snooze counts survive midnight.

Alarms follow the watch's local time when its time-zone offset changes.
Snoozes retain their elapsed-time deadline. Countdowns use the current offset;
the app does not predict future daylight-saving or time-zone changes.

If active checks observe a forward offset change no more than two minutes apart,
a skipped alarm can ring on the next check, with 15 minutes of recovery grace.
Only one alarm rings at a time. Another due alarm remains eligible for 15 minutes
after its target, or after an observed forward jump, and can expire while the
first alarm is sounding.

## Heart-rate status and wake detection

Regular sampling starts within 105 minutes of the next target. The status shows
warm-up progress such as `18/40`; `ready` means enough fresh data is available,
not that sleep detection is accurate. Outside that period, the app briefly
checks heart rate rather than sampling continuously.

The detector keeps up to 240 readings and needs 40 accepted readings for scoring
(about 10 minutes at the normal 15-second cadence). Early wake can use:

- At least 12 new steps within three minutes, with evidence expiring after
  three minutes.
- Sustained heart rate relative to the session's lowest baseline.
- A recent peak and decline in the heart-rate-based score, or a qualifying
  score near the end of the window. Recent stress data may raise the score.

These are heuristics, not validated sleep staging. The app does not read Garmin
Connect sleep stages. Quiet sitting, low awake
heart rate, or waking before sampling starts can evade detection. Missing or
stale heart-rate data prevents HR-based early wake, but does not delay the
set-time deadline. Old walking evidence expires because you may return to sleep.

## Build and install

Tested with Java and Connect IQ SDK **9.2.0**, targeting `fr265s`. From the
repository root (the folder containing `manifest.xml`), set `CIQ_SDK` to your
installed SDK directory and `GARMIN_SIGNING_KEY` to your developer key file,
then run:

```bash
"$CIQ_SDK/bin/monkeyc" -f monkey.jungle -d fr265s -w -r \
  -y "$GARMIN_SIGNING_KEY" -o smartalarm.prg
```

Use the signing key used for your existing installation. Transfer
`smartalarm.prg` to the watch's `GARMIN/APPS/` folder using your Garmin USB
transfer workflow. Replace this app's file; do not delete other apps or settings.
After installing, check your saved alarm settings and reopen Active Alarm Mode.

## Tests

From the repository root, run:

```bash
python3 scripts/test.py 3
```

This builds release and test executables and runs **56 native Monkey C tests**
three times in the Garmin simulator. The runner uses `CIQ_SDK` if set; otherwise
it reads Garmin's macOS SDK configuration. Generated logs, binaries, and
`verification.json` go in `bin/validation/`. Its generated signing key is for
local tests, not your existing watch installation.

See [design and testing notes](docs/design.md) for architecture, design choices,
and validation. Simulator tests do not replace an overnight test on your 265S.

## License

MIT. See [LICENSE](LICENSE).
