# Trishakti Defence Academy — Chapter-wise CBT workflow

Use this standard process for each next Agniveer Vayu Group X Physics chapter.

1. Source of truth: `Agniveer_Vayu_Physics_Chapterwise_PYQ_Bank_2023_2026.pdf`. Read the complete chapter section and any embedded diagrams. Preserve original question number, exam date, original paper question number, options and keyed answer.
2. Verify every answer independently. For numerical questions, show/check the calculation. Do not invent PYQs. If extra practice questions are added, label them separately as academy practice, not PYQ.
3. Build a separate chapter folder in `ajayhereonly/Testss`; never delete or overwrite earlier chapter folders.
4. Each CBT includes Trishakti Defence Academy branding, student name, roll number, English/Hindi/bilingual modes, timer, question navigation, +1 correct, −1/3 incorrect, 0 unanswered, result analysis, explanations and print/save-PDF answer sheet.
5. Match timer to chapter length; keep the UI colorful, polished and mobile responsive.
6. Test the live page: start flow, language selection, every question and option, navigation, timer, scoring, result and PDF print. Check browser errors.
7. Deploy through the existing Vercel project and return the exact live URL plus GitHub folder/commit.


## Mandatory quality gate (apply to every chapter and every test)

8. Before writing any HTML, classify every item as a verified PYQ (with source/page/year/question reference) or clearly labelled academy practice. Never present generated practice as a PYQ.
9. Audit every MCQ: one unambiguous correct answer; all four options plausible, relevant and dimensionally consistent; no unrelated units or joke distractors. Independently recalculate every numerical answer and check theory answers against the source.
10. Prepare a solution for every question in both Hindi and English. Split each solution into genuine numbered steps: concept/formula, substitution or reasoning, calculation, and a clearly highlighted final answer where applicable. Never rely on punctuation alone to guess step boundaries; author explicit step arrays.
11. Answer-sheet review must show question number, attempt status, student's selected answer, correct answer, bilingual worked solution, and clear correct/incorrect/unattempted status. Check negative marking and percentage calculations, including negative scores and all-unattempted/all-correct cases.
12. Validate the entire student flow on desktop and a narrow Android viewport: required student details, all language modes, start, navigation, answer persistence, timer expiry, manual submit, score, answer review, print/PDF layout and no clipped text or horizontal overflow. Verify every question, not only the first.
13. Run a content audit after deployment: compare all 25 (or chapter-defined count) question stems, options, answer keys and explanations against the approved source bank. Record any unresolved source ambiguity rather than guessing.
14. Commit the HTML and workflow updates without touching earlier test paths; verify the production deployment reaches READY, then open the exact live URL and test the deployed build before reporting it as verified.

15. Track time spent on every question: start timing when a question is displayed; accumulate time across revisits; stop and record the active question time on navigation, submit, and timer expiry. Show a live per-question elapsed timer during the test.
16. In the result report, show each question's time, correctness/attempt status, total question time, average time per question, and the longest-time question. Keep timing data tied to the test attempt; do not claim persistent student history unless a backend/database and student identity-based storage have actually been implemented.
17. Explain the timing method clearly: time is counted while the question is on screen, including time spent revisiting it. Test all navigation paths to ensure time is neither lost nor double-counted.

18. In every answer sheet, show time spent for a question inside that same question's review card, alongside its question number, status, selected answer, correct answer, and worked solution. Do not place per-question times in a detached time-analysis list. If an overall time summary is useful, it may appear separately only as supplementary information.
