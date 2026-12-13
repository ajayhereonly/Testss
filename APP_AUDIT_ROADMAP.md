# Trishakti Defence Academy — Completion Checklist

Audit/build scope: 13 December 2026  
Repository: [ajayhereonly/Testss](https://github.com/ajayhereonly/Testss)  
Supabase project: `fvocbaawmqmypctdvbla`

**Status:** `[x]` implemented in source/backend; `[~]` implemented but an external setup or live-device test remains; `[ ]` not implemented.

## Completion metrics

- **54 implemented**, **3 partially implemented**, **14 remaining**.
- Fully implemented items: **76%** of this 71-item checklist.
- Partial items are not counted as complete. This is a code/backend checklist, not certification that the app is production-ready.

## Accounts and access

- [x] Student registration and email/password login.
- [x] Teacher login using trusted Supabase app metadata.
- [x] Student/teacher route separation.
- [x] Student profile display and editing.
- [x] Row-level security and account-owned student data.
- [~] Password recovery UI and Android deep-link code; the redirect URI must still be allow-listed in Supabase Auth settings.
- [ ] Teacher invitation, role assignment and account administration.

## Student test experience

- [x] Online test catalogue loaded from Supabase.
- [x] Search by title and description.
- [x] Filter by published subject and difficulty.
- [x] Cloud-synced test bookmarks across devices.
- [x] Hide archived and not-yet-scheduled tests from students.
- [x] Timed CBT with server-side start-time enforcement in the app.
- [x] Automatic answer saving.
- [x] Resume unfinished tests from History and Dashboard.
- [x] Question palette and answer navigation.
- [x] Persisted mark-for-review.
- [x] Server-side marks and negative marking.
- [x] PNG/JPG/SVG question images.
- [x] Submission summary with correct/wrong/unanswered counts.
- [x] Per-question selected/correct answer and explanation review.
- [x] Student attempt history.
- [x] In-app notification history and FCM token registration.
- [~] Android test-publish push pipeline; actual delivery still needs a registered Android device and live notification test.
- [x] Removed the two old bundled offline tests (Sequence and Series and Air Force Number Series), their screens and WebView dependency.
- [ ] Separate topic-practice, timed-practice and full-mock modes.

## Teacher test operations

- [x] Create tests with duration and marking scheme.
- [x] Tag new tests with optional subject, chapter and difficulty.
- [x] Add four-option questions, answer keys and explanations.
- [x] Attach image URLs to questions.
- [x] Publish and unpublish tests.
- [x] Schedule tests.
- [x] Import selectable-text PDFs into reviewed drafts.
- [x] Edit questions and answer keys in the teacher web panel.
- [x] Delete eligible draft questions safely.
- [x] Archive and restore tests.
- [x] Duplicate tests.
- [x] View student attempts and result breakdown.
- [x] Export student result rows to CSV.
- [ ] Bulk CSV/Excel/JSON question-bank import with validation and question tagging.

## Academy management and learning

- [x] Subject, course and chapter hierarchy.
- [x] Study-material catalogue for notes, PDFs, videos and links.
- [x] Create and publish study material from Teacher Academy Manager.
- [x] Assignments, student submissions and teacher grading/feedback.
- [x] Student doubt submission and teacher replies.
- [x] Live-class timetable and meeting links.
- [x] Academy announcements with batch/student targeting fields.
- [x] Batch creation and student enrolment.
- [x] Attendance entry and student attendance view.
- [x] Fee ledger entries and student fee summary.
- [ ] Integrated online fee collection, payment gateway and receipts.
- [ ] Video watch-progress tracking and in-app playback.
- [ ] Parent/guardian account and progress view.

## Analytics and communication

- [x] Student average-score and accuracy metrics.
- [x] Student leaderboard from server-side aggregated results.
- [x] Teacher result reports and CSV export.
- [~] Push infrastructure is deployed; real-device delivery/permission verification remains.
- [ ] Chapter-wise weak-area, time-per-question and score-trend analytics.
- [ ] Teacher participation and question-difficulty analytics dashboard.
- [x] Targeted Android push delivery for published academy announcements (all students, a batch or one student); real-device verification remains pending.

## Production readiness

- [x] GitHub Actions release-APK build workflow.
- [x] Supabase Vault for Firebase service-account credentials.
- [x] RLS protection and server-side answer calculation.
- [x] Owner-checked submitted-answer review RPC.
- [x] Batch-membership policy fix and foreign-key/RLS performance tuning.
- [ ] Signed production APK and Play Store release configuration.
- [ ] Automated Flutter widget/integration tests and backend tests.
- [ ] Crash reporting and production error alerts.
- [ ] Backup schedule and restore drill.
- [ ] User data export/deletion, consent and retention workflow.
- [ ] Continuous monitoring for database, egress, Edge Function and push failures.

## Remaining external setup

1. Add `com.trishakti.defenceacademy://login-callback` to Supabase Dashboard → Authentication → URL Configuration → Redirect URLs. The APK workflow adds the Android intent filter.
2. To distribute a Play Store/production build, configure the private Android signing key as GitHub Actions secrets.
3. Install the resulting APK on a real Android device, sign in, register its FCM token and verify a published-test notification end-to-end.

## Build rule

New online tests/questions are published in Supabase and appear after refresh. They do not require rebuilding the APK. Rebuild only when Flutter code, dependencies or bundled assets change.
