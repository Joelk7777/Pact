# Pact V1 release notes

## Build and backend

Select the Pact scheme, use the local configuration example in Config, and run on iPhone. The project targets iOS 17.0. Supabase Swift is pinned in Package.resolved. Apply the SQL migrations in filename order to each new environment. The development backend has ten core tables.

Discover supports exact Pact ID lookup, friend requests and private invitations. Chats supports accepted friends, direct conversations, groups, message history, unread state and Realtime. Private message bodies, invite hashes and report evidence are never part of a public directory. Group owners can rotate or revoke one-day invites and remove participants. Removing a participant invalidates the current invite. Only the moderated operator role should access reports in Supabase Studio. The application ships with messaging disabled server-side, including direct RPC calls. Global and public messaging are outside this release.

## Moderation handover

Assign a reviewer and backup before enabling private sends. Review unreviewed reports in the restricted dashboard daily. Investigate the referenced message and participants, remove abusive content, and suspend abusive accounts in Auth. Pause private sends during an incident. Mark reviewed reports and delete retained report evidence once the case is closed. The reports table retains only the reported text and reason if an account is deleted, and removes the account reference. Never copy private journals or signatures into a moderation case.

When the operator is in place, use a reviewed backend migration to replace the constant returned by pact_private.messaging_enabled() with true. Revert to false to stop all new sends. Run supabase/tests/community.sql against development for group access, blocks, duplicate retries, reports, rate limits and the disabled release gate. Its temporary send capability and test users are confined to a rolled-back transaction. Run supabase/tests/practice.sql for tracking and rewards.

## Apple configuration and device checks

Use a registered app identifier and Apple development team with Sign in with Apple and Family Controls. Match the native bundle ID to the Supabase Apple provider. For distribution, request Apple's Family Controls distribution entitlement and regenerate the provisioning profile. Block Now uses individual authorization, Apple's picker and a named ManagedSettings store on the user's iPhone. The selection is saved locally. The simulator exposes the unavailable state. Blocking lasts until stopped; V1 has no schedule and needs no Device Activity extension.

On a signed iPhone, test denial, approval, revocation, an empty selection, selected apps and web domains, Stop, and relaunch. Confirm restrictions by opening an actual selected target and an unselected control. Verify appearance after stopping or changing authorization.

Deploy supabase/functions/delete-account with JWT verification. Configure APPLE_CLIENT_ID and APPLE_CLIENT_SECRET as server-side secrets; rotate the Apple client secret before expiry. Deletion requests require a fresh matching Apple authorization code, revoke Apple access, remove private signature storage, and delete the authenticated account and its dependent records. Test on a disposable signed-in account, including denial and retry. Keep Supabase admin keys and Apple credentials off the device.

## Final acceptance outside the simulator

Run the onboarding flow with an Apple account, confirm the signature persists, restore a session, and test deletion. With two signed-in test devices, verify Realtime delivery, pagination, membership withdrawal, duplicate completions and coin reconciliation. Test VoiceOver with a user, Reduce Motion, large text, physical haptics and the minimum iOS 17 runtime. Confirm the provisional chapter thresholds before release. The current Sanctuary uses original 2D artwork with chapter-specific crop and light levels; avatar rendering remains reserved.

## Verification in this workspace

The final Debug build ran on iOS 26.5 Simulator and an unsigned Release build compiled for generic iPhone hardware with a 17.0 deployment target. The database tracking and multi-user community suites passed on the development project. Populated DM and group layouts were also inspected using isolated simulator fixtures. The app's normal preview contains no manufactured conversations or balances. Discover, Chats, the unavailable blocking sheet, and accessibility-sized Home were visually checked. The deployed deletion endpoint rejected an unauthenticated request with HTTP 401. A successful Apple sign-in, a destructive deletion of a disposable account, physical enforcement, and a two-device authenticated Realtime session remain release checks.

Supabase security advisors flag the intentionally deny-by-default community tables and authenticated privileged RPCs. Keep raw table grants closed, use callers’ verified identities inside RPCs, and rerun multi-user authorization tests whenever access logic changes.
