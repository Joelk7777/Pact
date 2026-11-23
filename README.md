# Pact for iPhone

Open Pact.xcodeproj, select the Pact scheme and run on an iPhone simulator. The deployment target is iOS 17. Accounts use Supabase Auth for email and password. Apple sign-in appears after the Apple provider is enabled. Sanctuary preview is labeled, stays on the iPhone, and is separate from an account.

Pact/App owns the tab shell. Each tab hosts a NavigationStack. JourneyRoot restores the session and presents onboarding or the existing tab shell. DesignSystem owns the palette, panel and section typography. Welcome and Sanctuary share original Threshold artwork.

## Supabase setup

Copy Config/Local.xcconfig.example to Config/Local.xcconfig and enter the project hostname and publishable key. The local override is ignored by Git. BackendConfiguration reads the built bundle and returns nil when settings are missing. Enable Apple in Supabase Auth with the signed app bundle ID, select your Apple signing team and enable Sign in with Apple for its App ID. Only use a client publishable key.

## Database boundary

Apply all versioned migrations in order. Profiles and commitments hold private onboarding data. Daily entries and activity completions power tracking and rewards. Friendships, conversations, members, messages, blocks and reports support private accountability. Signatures live in private Storage. Task definitions and scene assets stay in the app.

See [release notes](RELEASE.md) for native blocking setup, the moderation handover, account deletion and remaining device verification.

## Daily practice

Tracking needs an authenticated account and the practice and goal-preferences migrations. Debug Sanctuary preview supports browsing, date navigation and offline coping exercises. Preview calendar notes are saved only on the device, are labeled as such, and are removed when leaving preview; all other preview saves are disabled. The server computes the current day from the account zone, grants 10 coins per check-in and 5 per other catalog activity, and deduplicates rewards by owner, day and activity. Balance and chapter progress are derived from immutable awarded completions. Sanctuary chapter thresholds of 12 and 32 activities are provisional design values.

Home, Calendar, Tasks and Studio share one account-scoped store. Open screens refresh on foreground, every 30 seconds while active, and after a successful save. Past journal edits earn no coins. Weekly reduction targets use Monday through Sunday. Run supabase/tests/practice.sql against a development database to exercise the tracking RPCs with isolated authenticated identities; test data rolls back.

Daily tasks (migration 202611231600_daily_tasks) assign three tasks per account day from a 57-task library, one per category where possible, stable through the day and not repeating yesterday's. The Swift library in TaskLibrary.swift and pact_private.daily_task_library() must list the same ids. Completing a task earns 5 coins, or 10 when a private video already exists at task-videos/<uid>/<day>_<task>.mov; completion is once per task per day and a completed task can't take a new video. Videos are optional and unreviewed, readable and deletable only by their owner, and removed by delete-account. Up to six swaps a day, and "don't suggest" choices stay on the device. Preview plans and clips stay on the device and earn nothing. Guided exercises live in Exercises.swift, need no account, and record nothing. Run supabase/tests/daily_tasks.sql to check assignment, rewards, swaps and storage access; test data rolls back.
