# Reasoning Student App — Implementation Notes

This app lives in `trishakti-app/` and uses the Supabase project `fvocbaawmqmypctdvbla`.

## Implemented in this build series
- Student login flow retained.
- Published test catalogue now includes upcoming scheduled tests; question records remain hidden until their scheduled start.
- Teacher can create either a practice paper (two attempts) or a live paper (one attempt, fixed scheduled start).
- Server-side `start_test_attempt` enforces the attempt policy and returns an existing unfinished attempt when a student resumes.
- Attempt number is stored and shown in history.
- Test result screen and history expose first-attempt and best-score leaderboards.
- Official first-attempt ranking and best-score ranking are separate per test.
- Live teacher monitor streams `test_attempts` and groups each question's selected A/B/C/D options with student first names.
- Live test bottom bar has seven emoji reactions, a question-specific chat composer, and a gift picker.
- Chat/reaction/gift events stream to participating student screens; chat bubbles float upward and fade.
- Live messages are limited to 50 chat messages per student per minute.
- Teacher GIF & Sound Library supports GIF + MP3 uploads and seven independent reaction sound uploads.
- GIF gift events display the uploaded animation; matching MP3 and reaction sounds play on connected devices.

## Teacher setup
1. Sign in using a teacher account with `app_metadata.role = teacher`.
2. In the teacher dashboard, create a test and select either Practice or Live.
3. Set a scheduled date/time for a live test, add questions, then publish it.
4. Open **GIF & Sound Library** to upload the four paired gift GIF/MP3 files and the selected reaction sound files.
5. Use **Live Monitor** on a live test to see joined students and question-wise answer selections.

## Current media state
The app contains the upload/streaming system. Gift media files are not pre-seeded in Supabase Storage; the teacher must upload the supplied gift pack from the GIF & Sound Library. Reaction sounds remain optional until their MP3s are uploaded.

## Important validation
A successful Android CI build confirms compilation and packaging only. Before production use, test with at least two student accounts and one teacher account:
- scheduled live start and shared timer,
- first-attempt-only enforcement on live tests,
- first + second attempt on practice tests,
- per-question live answer updates,
- cross-device reactions, gifts, MP3 playback and floating chat,
- first-attempt and best-score ranking.

The login flow and existing test/question data were not deleted by this work.
