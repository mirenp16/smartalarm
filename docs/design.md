# Design and testing

Smart Alarm is designed for waking from sleep, combining a fixed alarm deadline
with an optional early-wake window. It is not intended for general reminders or
other daytime alarms. The watch app owns scheduling, sensor sampling, alerting,
and saved settings.

At bedtime, the user enables Garmin Sleep Mode with Touch OFF before opening
Active Alarm Mode and leaving it running overnight. These watch settings help
prevent accidental palm gestures from closing the app; the app does not change
them automatically.

## Architecture

| Component | Responsibility |
|---|---|
| `AlarmClock` | Local calendar coordinates and current time-zone offset |
| `AlarmEngine` | Select the eligible alarm, enforce deadlines, and determine when sampling is needed |
| `AlarmStore` | Persist alarms, completed occurrences, ringing, and snooze state |
| `SleepDetector` | Collect sensor input and estimate early-wake opportunities |
| `BedsideView` | Run Active Alarm Mode, display status, and drive periodic checks |
| `RingingView` and `PasscodeView` | Alert, snooze, dismiss, and confirm exit |
| Menus and pickers | Create alarms and edit a working copy before saving |
| `SetupGuide` | First-launch setup, saved default passcode choice, and scrollable Help |

## Setup and Help

Setup has three screens. The first scrolls and includes the Sleep Mode/Touch OFF
note. NEXT and LATER stay disabled until the final lines have been displayed.
Returning to that page during the same setup keeps it unlocked; leaving and
relaunching unfinished setup requires reading it again. The passcode question
fits the 265S without scrolling. All Set scrolls through the selected default
explanation, master code when ON, and next steps. The passcode question uses YES/NO
cues next to UP/DOWN. YES opens code entry and continues after the saved-code
screen closes; cancelling returns to the choice
without enabling passcodes. NO goes directly to All Set. The summary shows the
selected default and includes the master code only when passcodes are ON.

The answer stays pending on All Set and is saved, with setup marked complete,
only when DONE is pressed. Going back from All Set discards it, so changing the
answer on the way back saves the new one. BACK on the first setup screen is
labelled LATER: it opens the main list without completing setup, so setup
returns on the next launch. A code saved after YES is stored immediately,
independent of the pending answer.

Passcode Setup in the main menu has a Default Passcodes switch and a separate
Change Passcode action. The switch saves immediately; changing it does not
change the shared code or setup completion.

The chosen default applies to new alarms. Existing alarms and per-alarm
overrides are preserved. A completed setup does not appear on later launches,
and pending ringing/snooze recovery bypasses an unfinished setup.

Help is available from the main menu and never changes settings. It contains
the detailed Wake Window, Active Alarm Mode, and Passcode explanations. Titles
and text are centered, with body scrolling confined to a measured rectangle
clear of the title, footer, and bezel cues. Blank-line spacing is compacted in
the compact passcode question so every line fits; Help keeps full rows and
exposes the entire text.
Blue arrows beside UP/DOWN indicate available scroll directions. The down arrow
disappears at the end, and the up arrow appears once text has been scrolled.

Option descriptions and message notices use measured font heights, with room
reserved for their controls. Long notices scroll with UP/DOWN and show blue
arrows when more text is available. Regular and heading fonts are cached.

## Scheduling and state

The scheduler first handles a due snooze, then selects the earliest eligible
regular target. An alarm may ring early only inside its configured wake window.
At the set time, the deadline takes priority over sensor availability, warm-up,
and score. Checks normally run every 15 seconds near the target.

Each scheduled occurrence belongs to its target's local date and time, even
when its wake window begins the previous evening. Recording completion before
showing the ringing screen prevents ordinary duplicate rings after a restart.
The store retains eight completed occurrences per alarm.

Repeating alarms remain enabled for future scheduled days; Once alarms switch
off when they ring. Each alarm has a separate elapsed-time snooze deadline.
Pending snoozes persist in an ID-to-deadline map and are served earliest first;
equal deadlines use alarm ID order. The previous single snooze slot is imported
once when upgrading. Serving, dismissing, deleting, or rescheduling an alarm
clears only that alarm's snooze; confirmed session exit clears them all.
Reopening Active Alarm Mode before a dismissed repeat's target explicitly rearms that occurrence
for the set time, bypassing early-wake scoring. Reopening at or after the target
leaves it completed. Recent ringing and pending snoozes resume first.

Settings, completion records, and session state persist locally. Reentry can
recover ringing within 15 minutes of its start and snooze up to 15 minutes after
its deadline. Confirmed exit cancels pending ringing and snooze while retaining
alarm settings.

## Wake detection and power use

The detector uses a bounded buffer of 240 heart-rate readings, with 40 accepted
readings required for scoring. It combines relative heart-rate elevation and
variability; recent stress data can raise the score. Sustained elevated heart
rate or recent walking can also indicate a wake opportunity. Walking evidence
and score peaks expire so old activity does not justify a later early ring.

The detector checks freshness, breaks awake streaks on missing data, and
recalibrates after long gaps. Its score is a heuristic, not a measured sleep
stage. Quiet wakefulness and physical sensor errors remain limitations.

Regular sampling begins within 105 minutes of the next target. Outside that
period, a brief heart-rate check supplies status without continuous sampling.
Timers use a slower cadence away from alarms, and views release sensors when
sampling is no longer needed. There is no background alarm service: the user
must leave Active Alarm Mode running. The exit passcode prompt continues alarm
checks, and ringing continues during dismissal code entry.

## Local time and recovery

Calendar targets use the watch's current local offset. Snooze keeps its elapsed
duration across offset changes. The app does not predict future transition
rules. If active checks observe a forward offset change no more than two minutes
apart, skipped targets remain eligible for 15 minutes after that change.

Only one alarm rings at a time. Other due alarms remain eligible for 15 minutes
after their target or an observed forward jump, and may expire while another
alarm is sounding. Retained completion history covers ordinary repeated hours
and adjacent dates, not unlimited backward travel. A legacy Once alarm without
a saved offset acquires the current offset during migration.

## Validation

Run `python3 scripts/test.py 3` from the repository. The runner builds release
and test executables for `fr265s`, then runs native Monkey C tests against the
production scheduler, store, and detector with a controlled clock and synthetic
sensor inputs. Test helpers are excluded from release builds.

Coverage includes wake-window boundaries, awake and walking input, stale or
missing readings, warm-up, peak expiry, deadlines, rearming, snooze and ringing
recovery, midnight windows, offset changes, repeat masks, editing, deletion,
passcodes, picker bounds, and the 20-alarm capacity. Snooze tests cover concurrent
deadlines, dismissal/deletion isolation, upgrade migration, reentry expiry, and
a full queue of 20 alarms. UI tests measure wake-window descriptions, message
rows, and ringing-screen spacing and dismissal hints. They also check that long
notices can reach their final line. Setup tests cover both
default choices, scrolling before leaving the first setup page, saving only on
DONE, backing out of All Set and changing the answer, saved-code continuation,
cancellation, alarm-session recovery, read-only Help, changing the default after setup without changing saved alarms,
measured font widths/heights, and reaching every Help page's end.

A passing validation on SDK **9.2.0** runs **56 tests in each of three runs
(168 test executions)**, with both builds completing without warnings.
`verification.json` records hashes of the tested source, resources, build
settings, and runner, so rerun the suite after changing any of them.
Documentation is not part of the hashed inputs.

Generated evidence lives under `bin/validation/`:

| Output | Contents |
|---|---|
| `tests-1.log` through `tests-3.log` | Complete simulator results |
| `verification.json` | Run/test counts, input hashes, and compiled binary hashes |
| `smartalarm.prg` and `tests.prg` | Builds signed with the local validation key |

The runner rejects incomplete results and changes to validation inputs. It uses
a content-specific executable filename, checks the passing footer and expected
test count, and retries connection failures rather than failed tests.

Simulator tests do not establish physical sensor accuracy, overnight battery
use, sound/vibration, or every UI transition. On the Forerunner 265S, verify early
wake, the set-time deadline, snooze, passcode dismissal, session recovery, and an
overnight run with normal settings. Use a native Garmin backup during validation.
