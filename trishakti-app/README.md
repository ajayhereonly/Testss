# Trishakti Defence Academy — Android App

Flutter Android application for Trishakti Defence Academy.

## Student features

- Student registration, email/password sign-in, profile management and password recovery.
- Online CBT catalogue loaded from Supabase with search, subject/difficulty filters and account-synchronised bookmarks.
- Timed test engine, answer autosave, resume, question palette and persistent mark-for-review.
- Server-side negative marking and scoring, image questions (PNG/JPG/SVG), detailed answer/explanation review and test history.
- Academy Hub: published subjects, courses, chapters, study materials, assignments, doubt support, live classes, announcements, attendance, fee records and leaderboard.
- Notification history and Firebase Cloud Messaging.

The two older bundled offline tests (Sequence and Series and Air Force Number Series) have been removed from this app build. Online tests are delivered from Supabase.

## Teacher features

- Flutter teacher panel for test creation, scheduling, publishing, question creation and reports.
- Academy Manager for subjects, courses, chapters, materials, batches, student enrolments, assignments and grading, doubts and replies, live classes, announcements, attendance and fee records.
- Separate teacher web panel for PDF extraction/review, question editing/deletion, test archive/restore/duplication and CSV result export.

## Backend and security

Supabase project: `fvocbaawmqmypctdvbla`.

The app uses Supabase Auth and RLS-protected data tables. The `submit_test_attempt` function computes marks server-side. `get_attempt_review` checks attempt ownership and submission before revealing correct answers. Firebase service-account credentials are stored in Supabase Vault, not GitHub.

## Password recovery setup

The APK build adds the Android deep-link handler `com.trishakti.defenceacademy://login-callback`. Add that exact URI to Supabase Dashboard → Authentication → URL Configuration → Redirect URLs. Password reset emails will not return to the app until that allow-list entry is saved.

## Update model

- Publishing or editing online test content in Supabase does **not** require a new APK.
- Flutter app code, dependency or bundled asset changes trigger GitHub Actions.
- GitHub Actions creates an unsigned release APK artifact. Play Store/production distribution still requires a private Android signing key configured as GitHub Actions secrets.

## Roadmap

See [APP_AUDIT_ROADMAP.md](../APP_AUDIT_ROADMAP.md) for the checklist, outstanding items and external prerequisites.
