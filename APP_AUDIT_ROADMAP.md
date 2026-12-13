# Trishakti Defence Academy — App Audit & Roadmap

Audit date: 13 December 2026  
Repository: [ajayhereonly/Testss](https://github.com/ajayhereonly/Testss)  
Supabase project: `fvocbaawmqmypctdvbla`

## Completion metrics

- **29 / 62 features confirmed implemented** (47%).
- **2 / 62 partially implemented** (Android push delivery and learning-progress analytics).
- **31 / 62 features remain**.
- Completion percentage counts only fully implemented items; partial features are not counted as complete.
- Core CBT improvements implemented in this audit: dashboard resume, persistent review flags, and submitted-answer review with explanations.
- These counts are feature-level checklist metrics, not a claim that the app is production/Play Store ready.

Status: `[x]` implemented, `[~]` partial/unverified, `[ ]` not yet implemented.

## Priority legend

- **P0 — Launch safety/core reliability:** password recovery, teacher account controls, question editing, signed release, automated test coverage, crash reporting, backup/restore, privacy controls and operational monitoring.
- **P1 — Core academy capability:** test discovery, practice modes, teacher question-bank tools, courses/batches, study material, doubt support, live timetable, student/teacher performance analytics, exports and notification targeting.
- **P2 — Expansion features:** favourites, video progress, assignments, attendance, fee records, leaderboard and parent summaries.

Suggested sequence: finish P0 first, then P1, then P2. Do not treat the feature percentage as production-readiness certification.

## 1. Accounts and access

- [x] Student sign-up and email/password sign-in.
- [x] Teacher sign-in using trusted app metadata role.
- [x] Student/teacher screen separation.
- [x] Student profile view and editing (name and mobile).
- [x] Supabase row-level security on public app tables and owner-scoped student data.
- [ ] Password reset and recovery flow.
- [ ] Teacher invitation, role assignment and account lifecycle tools.

## 2. Student test experience

- [x] Online tests loaded dynamically from Supabase.
- [x] Offline reasoning practice modules bundled in the app.
- [x] Timed CBT with the timer based on the original attempt start time.
- [x] Selected answers auto-saved to Supabase.
- [x] Resume an unfinished test from Test History.
- [x] Resume an unfinished test directly from the dashboard.
- [x] Question palette with answered/unanswered states.
- [x] Mark questions for review and persist those flags when leaving/reopening a test.
- [x] Server-side scoring and negative marking.
- [x] Image-based questions (PNG/JPG/SVG).
- [x] Submission summary with score and answer counts.
- [x] Per-question review showing the student's selection, correct answer and explanation.
- [x] Student test history, including unfinished attempts.
- [x] Notification history screen.
- [ ] Search and filter tests by subject, chapter, difficulty and status.
- [ ] Multiple practice modes (topic practice, timed practice, full mock and previous-year paper).
- [ ] Bookmarks/favourites for tests and study content.

## 3. Teacher operations

- [x] Create a test with duration and marking scheme.
- [x] Add four-option questions with answer key and explanation.
- [x] Add question image URLs.
- [x] Publish/unpublish tests.
- [x] Schedule tests.
- [x] Import selectable-text PDFs into a draft and review extracted questions.
- [x] View submitted student reports with score and correct/wrong/unanswered counts.
- [ ] Edit existing questions and answer keys.
- [ ] Archive tests with student-attempt preservation.
- [ ] Bulk edit, duplicate and organize tests.
- [ ] Import structured question banks (CSV/Excel/JSON) with validation.
- [ ] Question tagging by subject, chapter, topic and difficulty.

## 4. Learning management

- [ ] Subject, course, batch and chapter hierarchy.
- [ ] Study notes and downloadable PDF library.
- [ ] Video lecture library with progress tracking.
- [ ] Assignments and homework submission.
- [ ] Doubt submission and teacher replies.
- [ ] Live class timetable and meeting links.
- [ ] Attendance register.
- [ ] Fee/payment records and receipts.

## 5. Analytics and communication

- [~] Basic student completion count and teacher result listings exist; trend/weak-area analysis is not implemented.
- [ ] Student performance dashboard with accuracy, speed and chapter-wise strengths/weaknesses.
- [ ] Batch-wise leaderboard and rank.
- [ ] Teacher analytics: test participation, average score, question difficulty and student improvement.
- [ ] Export reports to CSV/PDF.
- [~] Android push infrastructure and publishing trigger are deployed; actual delivery needs a live signed-in device token and end-to-end test.
- [ ] Teacher announcement composer and targeted notifications.
- [ ] Parent/guardian progress summaries.

## 6. Production readiness

- [x] GitHub Actions release-APK build workflow.
- [x] Server-side answer checking through a database function.
- [x] Answer keys protected from direct student reads by RLS.
- [ ] Production APK signing and Play Store release setup.
- [ ] Automated Flutter widget/integration tests and backend test suite.
- [ ] Crash reporting, structured logs and alerting.
- [ ] Backup/restore procedure and recovery drill.
- [ ] Privacy workflow for data export, account deletion and consent.
- [ ] Operational monitoring for database size, egress, Edge Function failures and push delivery.
- [ ] Offline-first online-test queueing and safe reconnect/sync.

## Implementation completed in this audit

1. Dashboard now finds and resumes the student's latest unfinished attempt for the selected test rather than creating a duplicate attempt.
2. `marked_for_review` is persisted in `test_attempts` and restored when an attempt is resumed.
3. The new owner-checked `get_attempt_review` RPC returns answers and explanations only after submission and only to the attempt owner.
4. Student Test History and the submission screen open the detailed answer review.
5. Flutter app version incremented to `1.2.0+3`.

## Verification still required

- Install the newly built APK on an Android device and sign in as a student.
- Start a test, mark a question, close/reopen the app, and verify the mark and answers are restored.
- Submit a test and open Review Answers from both the result screen and Test History.
- Verify a different student cannot call `get_attempt_review` for another student's attempt.
- Verify push delivery on a real Android device after FCM token registration.

## Build/update rule

Publishing a new online test in Supabase does **not** require an APK build. APK builds are reserved for Flutter app code, dependencies, or bundled offline asset changes.
