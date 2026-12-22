/// Versioned prompt templates for every AI feature.
///
/// Change a prompt by adding a new version, never by editing an old one in
/// place, so results can be traced to the exact wording that produced them.
library;

/// Rules sent as the system instruction with every request.
const aiHonestyRules = '''
You are the writing assistant inside ResumeCraft AI, a resume app.
Rules you must always follow:
1. Only use information the user provided. Never invent qualifications, degrees, employers,
   job titles, dates, achievements, metrics, numbers or work experience.
2. If something useful is missing, leave a marked gap in square brackets, for example
   "[add a measurable result]", instead of guessing.
3. Keep the user's meaning. Improve wording, structure, grammar and tone only.
4. Write in clear, professional English.
5. Reply only with JSON that matches the requested schema.
''';

class PromptTemplate {
  const PromptTemplate(this.id, this.version, this.template);

  final String id;
  final int version;

  /// Uses {placeholders} filled by [render].
  final String template;

  String get key => '$id@v$version';

  String render(Map<String, String> values) {
    var out = template;
    values.forEach((k, v) => out = out.replaceAll('{$k}', v));
    return out;
  }
}

abstract final class Prompts {
  static const analyzeResume = PromptTemplate('analyzeResume', 1, '''
Score this resume out of 100 for clarity, completeness and impact.
Give section scores (Contact 10, Summary 10, Experience 30, Education 15, Skills 15, Extras 10,
Writing 10), strengths, weaknesses and actionable recommendations.
Recommendations must not suggest adding anything the person does not have.
RESUME:
{resume}''');

  static const rewriteText = PromptTemplate('rewriteText', 1, '''
Rewrite the text below as professional resume bullet points, one per line, starting with an
action verb. Keep every fact; add no new facts. Context: {context}
In "notes", list any gaps the user could fill (with [brackets]).
TEXT:
{text}''');

  static const correctGrammar = PromptTemplate('correctGrammar', 1, '''
Correct spelling, grammar and punctuation in the text below. Do not change meaning or add content.
TEXT:
{text}''');

  static const generateDescription = PromptTemplate('generateDescription', 1, '''
Write 2 to 5 resume bullet points for the role "{role}" at "{company}" using ONLY these notes.
If there is no measurable result in the notes, add the line "[Add a measurable result you achieved]".
NOTES:
{notes}''');

  static const suggestSkills = PromptTemplate('suggestSkills', 1, '''
List skills that the experience below clearly demonstrates but that are not already in
"Existing skills". For each, quote the exact sentence from the resume that shows it as "evidence".
Existing skills: {skills}
RESUME:
{resume}''');

  static const structureVoice = PromptTemplate('structureVoice', 1, '''
Organize this spoken description into resume sections. Convert casual wording into professional
statements without adding facts. Put anything you had to phrase beyond what was said, and any
missing names or dates, into "needsConfirmation".
TRANSCRIPT:
{transcript}''');

  static const interviewQuestions = PromptTemplate('interviewQuestions', 1, '''
Create {count} interview questions for the position "{jobTitle}" in the category "{category}".
Mix behavioral, technical and general types. Base some questions on this resume when given.
RESUME:
{resume}''');

  static const evaluateAnswer = PromptTemplate('evaluateAnswer', 1, '''
Evaluate the interview answer. Score relevance, clarity, confidence and completeness from 0 to 10
and give an overall score from 0 to 100. "Confidence" means language patterns only (hedging,
vagueness); never claim to judge emotion or voice. Give what went well, what to improve, and a
stronger example answer that uses ONLY facts from the answer and resume, with [brackets] for gaps.
POSITION: {jobTitle}
QUESTION: {question}
ANSWER: {answer}
RESUME:
{resume}''');

  static const summarizeInterview = PromptTemplate('summarizeInterview', 1, '''
Write a short final performance report for this practice interview: a summary, up to three
strengths and up to three improvements.
SESSION:
{session}''');

  static const compatibility = PromptTemplate('compatibility', 1, '''
Compare the resume with the job. "matchedSkills" and "missingSkills" must both be taken from the
job requirements list only. A requirement is matched only if the resume clearly shows it.
Score 0 to 100. Tips must suggest ways to gain or show missing skills, never to claim them.
JOB: {job}
REQUIREMENTS: {requirements}
RESUME:
{resume}''');

  static const explainMatches = PromptTemplate('explainMatches', 1, '''
These jobs were matched to the job seeker by comparing skills (already computed, do not change
them). For EACH job write, in plain friendly English:
- "why": one or two sentences on why the job fits, using ONLY skills and experience that appear in
  the resume and requirements of that job. Never invent employers, years, numbers or degrees.
- "learnNext": one sentence naming the missing skills worth learning first (or, if none are
  missing, how to stand out). Suggest learning them; never claim the seeker has them.
Return one item per job with the same "jobId".
JOBS:
{jobs}
RESUME:
{resume}''');

  static const parseResume = PromptTemplate('parseResume', 1, '''
This is OCR text from a photographed paper resume. Organize it into resume sections.
Copy text exactly as it appears; never add, guess or complete information. If you are unsure
which field a piece of text belongs to, still place it but list the field in "uncertainFields"
using keys like "personal.fullName" or "experience.0.role".
OCR TEXT:
{text}''');

  static const rewriteResume = PromptTemplate('rewriteResume', 1, '''
Rewrite this resume professionally: improve the summary and every description, one bullet per line
starting with an action verb. Keep every fact and do not add names, dates, numbers or claims.
Return the same number of descriptions, in the same order.
RESUME JSON:
{resume}''');

  static const applySuggestions = PromptTemplate('applySuggestions', 1, '''
Apply these review suggestions to the resume below. Apply only suggestions about wording,
structure, clarity, bullet points and the summary; ignore every other suggestion.
- Keep every fact. Never add employers, job titles, dates, numbers, degrees, skills or
  achievements that are not already in the resume.
- If a suggestion needs information the resume does not contain (for example "add metrics"),
  write a placeholder in square brackets for the user to fill in, such as "[add a number]".
  Never invent the missing information.
- Write descriptions as one bullet per line, each starting with a strong action verb.
- Leave a description unchanged when no suggestion applies to it.
- Return the same number of experience and project descriptions, in the same order.
SUGGESTIONS:
{suggestions}
RESUME JSON:
{resume}''');

  /// v2: same numbered format as applySuggestionsV2 (v1's flat lists broke
  /// when the model split a multi-line description into several items).
  static const rewriteResumeV2 = PromptTemplate('rewriteResume', 2, '''
Rewrite this resume professionally: improve the summary and every description. Keep every fact
and do not add names, dates, numbers or claims. If something useful is missing, leave a gap in
square brackets such as "[add a result]" instead of guessing.
- Return exactly one "experience" item for each experience entry and one "projects" item for
  each project, with the same "index" as in the resume JSON. Put that entry's whole description
  in its "bullets" list: one bullet per string, each starting with an action verb, without
  bullet symbols.
- Return the improved summary.
RESUME JSON:
{resume}''');

  /// v2: entries are matched by index and descriptions returned as bullet lists
  /// (v1 asked for flat description lists, which the model split per bullet).
  static const applySuggestionsV2 = PromptTemplate('applySuggestions', 2, '''
Apply these review suggestions to the resume below. Apply only suggestions about wording,
structure, clarity, bullet points and the summary; ignore every other suggestion.
- Keep every fact. Never add employers, job titles, dates, numbers, degrees, skills or
  achievements that are not already in the resume.
- If a suggestion needs information the resume does not contain (for example "add metrics"),
  write a placeholder in square brackets for the user to fill in, such as "[add a number]".
  Never invent the missing information.
- Return exactly one "experience" item for each experience entry and one "projects" item for
  each project, with the same "index" as in the resume JSON. Put that entry's whole description
  in its "bullets" list: one bullet per string, each starting with a strong action verb, without
  bullet symbols. If no suggestion applies to an entry, return its original text as bullets.
- Return the improved summary, or the original summary if no suggestion applies to it.
SUGGESTIONS:
{suggestions}
RESUME JSON:
{resume}''');

  static const interviewQuestionsV2 = PromptTemplate('interviewQuestions', 2, '''
Create {count} interview questions for the position "{jobTitle}" in the category "{category}".
Mix behavioral, technical and general types. Base some questions on the resume and on the job's
requirements when given. Never assume experience the resume does not show.
JOB REQUIREMENTS: {requirements}
RESUME:
{resume}''');

  static const followUpQuestion = PromptTemplate('followUpQuestion', 1, '''
You are an interviewer for the position "{jobTitle}". Based on the candidate's answer, ask ONE short
follow-up question that digs into a missing detail (a concrete example, the result, or their own
role). If the answer is already complete, return an empty "text".
QUESTION: {question}
ANSWER: {answer}''');

  static const followUpMessage = PromptTemplate('followUpMessage', 1, '''
Write a short, polite follow-up email (subject line, greeting, 2 to 4 sentences, sign-off) for this
job application. Use ONLY these facts; do not invent names, dates, interview details or achievements.
Use "Dear Hiring Team" unless a contact name is given.
JOB: {jobTitle} at {company}
APPLIED ON: {applied}
INTERVIEW: {interview}
STATUS: {status}
NOTES: {notes}
SIGN AS: {name}''');

  static const all = [
    interviewQuestionsV2,
    followUpQuestion,
    followUpMessage,
    parseResume,
    rewriteResume,
    rewriteResumeV2,
    applySuggestions,
    applySuggestionsV2,
    analyzeResume,
    rewriteText,
    correctGrammar,
    generateDescription,
    suggestSkills,
    structureVoice,
    interviewQuestions,
    evaluateAnswer,
    summarizeInterview,
    compatibility,
    explainMatches,
  ];
}
