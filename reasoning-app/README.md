# Reasoning App — prototype

A clean black-and-white reasoning test frontend for Trishakti Defence Academy.

## Included in this first deploy
- Student and teacher demo workspaces
- Reasoning test builder with four options, correct answer and explanation
- Saved-paper (two attempt) and live-test (one attempt) rules in the local demo
- Single-question test interface, timer, submit and answer-sheet review
- Demo leaderboard, student directory, announcements, chat and reaction controls
- Gift library placeholders for the four GIF/MP3 pairs already prepared

## Important limitations
This is a frontend prototype. Demo data is stored in the current browser via localStorage and is not shared across users or devices. Real authentication, Supabase database, server-enforced timing/attempt limits, cross-device realtime answer tracking, chat, notifications and media storage/playback must be connected before using it with students. The live monitor is currently a UI preview, not a live data feed.

## Run
Open index.html in a browser, or deploy this folder as a static site on Vercel.
