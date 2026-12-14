# Drift • iPhone prototype

Open **Drift.xcodeproj** directly in Xcode 16 or newer on a Mac. Use an Xcode version compatible with your iPhone's iOS version (minimum iOS 17). No packages or Watch app installation needed.

1. To try the demo first, select the Drift scheme and an iPhone simulator, then press ⌘R.
2. For your phone, sign into Xcode Settings → Accounts. Select the blue Drift project → Drift target → Signing & Capabilities. Select your team, leave automatic signing on and change the bundle ID to something unique such as com.yourname.DriftNight. Keep HealthKit enabled. If provisioning fails, check your team supports HealthKit.
3. Connect and trust your iPhone, enable Developer Mode if prompted, select the phone as the run destination and press ⌘R.
4. Choose Source → Connect Apple Health and allow read access to sleep, heart rate, HRV and respiratory rate. Wait for Watch sync, then pull down to refresh. For missing data check Apple Health → profile → Apps and Services → Drift and verify Watch sleep tracking. HealthKit leaves denied read access indistinguishable from missing data.

## Quick test
- Drag across the Night chart. The colored bands indicate stages. Look for the nearest sample time and gaps. Select a prior wake date.
- Open Daily notes, choose Yes, set two drinks and save. Relaunch and check that the entry persists. Change to No, then Unanswered, saving each time. Clear the text too to reset the entry.
- Switch between 7 and 30 nights in Trends. Tap a dated row to open Night. Check Vitals. Compare a real night against Watch samples in Apple Health.
- Return to demo using Source. Demo notes are independent. The app remembers your last source.

## Assumptions
The wake date groups Watch sleep between 6 pm the previous evening and noon local time. This can include evening naps and miss shift work. Travel may change the displayed grouping. Only Watch-identified samples are included. Overlapping sleep intervals count once. Means use sample start times during recorded sleep, excluding awake periods. HRV is the average of available SDNN readings. Lines connect readings up to ten minutes apart. The inspector reports the nearest sample within five minutes. Sleep stages are estimates.

Drift reads up to 60 days to show 32 selectable dates plus 28 days of baseline history. Trends end on the selected date and shorten at the oldest selectable date. Averages weight recorded nights equally and skip missing nights. Even one prior night can supply the comparison. This is a personal visualization, not a diagnostic tool.

Health readings stay in memory. Journal files use iOS complete file protection and are excluded from backup. Deleting the app removes these local notes. No network service, analytics, Health writes or alcohol correlation calculations. Drink counts are self-reported glasses or servings, without standardizing alcohol content.
