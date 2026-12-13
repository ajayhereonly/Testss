# Trishakti Defence Academy — Android App

Flutter student app scaffold for the TESTSS repository.

## Architecture
- Flutter Android client: student login, subject/chapter catalogue, CBT attempts and results.
- Teacher panel: separate protected web interface; PDF upload and publish workflow.
- Processing pipeline: PDF/OCR extraction -> question review -> versioned JSON question bank.
- API/database: serves published tests and stores student accounts and attempts. GitHub remains the versioned question-bank source; credentials and student records must not be stored in the public repository.

## Update model
Students install the APK once. The app fetches the published test catalogue from the backend on refresh; new tests do not require an APK update. APK updates are reserved for app-code changes.

## Build
The GitHub Actions workflow builds `app-release.apk` on pushes affecting `trishakti-app/` and uploads it as a workflow artifact. A signed production APK requires a private Android signing key configured as GitHub Actions secrets.

## Current scaffold status
The initial Flutter shell and CI build workflow are being established. Backend URL, authentication, database, teacher panel, PDF conversion and verified question content must be connected before this is a production-ready student app.
