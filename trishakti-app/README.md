# Trishakti Defence Academy — Android App

Flutter app for Trishakti Defence Academy. The current release contains student authentication, teacher access, online CBT tests, offline reasoning practice, test history, answer persistence, notifications and teacher-side test management.

## Current functionality

- Student registration, sign-in, profile editing and sign-out through Supabase Auth.
- Teacher sign-in based on the trusted `app_metadata.role` / `app_metadata.app_role` claim.
- Dynamic online tests loaded from Supabase. Publishing a new test does not require an APK rebuild.
- Offline reasoning practice modules bundled in the app.
- Timed CBT with question navigation, answer autosave, resume support, mark-for-review persistence, image questions and server-side scoring.
- Submitted test history and per-question answer/explanation review.
- Notification history and Firebase Cloud Messaging registration.
- Teacher dashboard for creating tests, adding questions, scheduling, publishing, and viewing student reports.
- Separate teacher web panel with reviewed PDF question import.

## Backend

Supabase project: `fvocbaawmqmypctdvbla`.

The application uses `academy_tests`, `test_questions`, `test_answer_keys`, `test_attempts`, `Students`, `app_push_tokens`, and `app_notifications`. RLS is enabled on public application tables. Correct answers are not exposed through the student table policy; score calculation is performed by the `submit_test_attempt` database function. Submitted answer review is returned by an owner-checked RPC.

Firebase service-account credentials remain in Supabase Vault and must never be committed to GitHub.

## Updates and builds

- New online tests and question content are created/published in Supabase; students receive them on refresh. These changes do not need an APK rebuild.
- Flutter/Dart app-code or dependency changes trigger the Android GitHub Actions workflow.
- GitHub Actions builds a release APK artifact. A properly signed production/Play Store release still requires a private Android signing key configured as GitHub Actions secrets.

## Roadmap

See the repository root file `APP_AUDIT_ROADMAP.md` for the current feature checklist, status markers, priorities and completion metrics.
