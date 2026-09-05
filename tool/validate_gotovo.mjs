import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const projectRoot = path.resolve(
  path.dirname(fileURLToPath(import.meta.url)),
  "..",
);
const integrationRoot = path.join(projectRoot, "integration", "gotovo");

function walk(root) {
  return fs.readdirSync(root, { withFileTypes: true }).flatMap((entry) => {
    const filename = path.join(root, entry.name);
    return entry.isDirectory() ? walk(filename) : [filename];
  });
}

function jsonl(filename) {
  return fs
    .readFileSync(filename, "utf8")
    .split(/\r?\n/)
    .filter((line) => line.trim().length > 0)
    .map((line, index) => {
      try {
        return JSON.parse(line);
      } catch (error) {
        throw new Error(`${filename}:${index + 1}: ${error.message}`);
      }
    });
}

function unique(values) {
  return new Set(values).size;
}

const files = walk(integrationRoot);
const findOne = (suffix) => {
  const matches = files.filter((filename) => filename.endsWith(suffix));
  if (matches.length !== 1) {
    throw new Error(`Expected one ${suffix}, found ${matches.length}`);
  }
  return matches[0];
};

const base = JSON.parse(
  fs.readFileSync(
    path.join(projectRoot, "assets", "data", "questions_b.json"),
    "utf8",
  ),
);
const baseIds = new Set(base.map(({ id }) => id));

const explanationFiles = files
  .filter(
    (filename) =>
      filename.endsWith(".jsonl") && filename.includes("обработано_"),
  )
  .sort();
const explanations = explanationFiles.flatMap(jsonl);
const explanationIds = explanations.map(({ id }) => id);
const duplicateBaseIds = [...baseIds].filter(
  (id) => base.filter((question) => question.id === id).length > 1,
);
const requiredExplanationFields = [
  "teacherExplanationRu",
  "whyOtherAnswersWrongRu",
  "reasoningStepsRu",
  "memoryTipRu",
  "keyTermsEsRu",
  "needsLegalReview",
  "reviewNoteRu",
];

const actual = jsonl(findOne("permiso_B_delta_2026_actual.jsonl"));
const future = jsonl(
  findOne("permiso_B_delta_2026_future_2026-10-01.jsonl"),
);
const patches = jsonl(findOne("permiso_B_patch_existing_2026.jsonl"));
const lessons = jsonl(findOne("lessons_all_for_study.jsonl"));
const mappings = jsonl(findOne("question_lesson_map_all_for_study.jsonl"));
const sections = JSON.parse(fs.readFileSync(findOne("sections.json"), "utf8"));

const validateQuestion = (question) =>
  typeof question.id !== "string" ||
  typeof question.questionEs !== "string" ||
  !Array.isArray(question.answersEs) ||
  !Number.isInteger(question.correctIndex) ||
  question.correctIndex < 0 ||
  question.correctIndex >= question.answersEs.length ||
  question.correctAnswerEs !== question.answersEs[question.correctIndex]?.text;

const allKnownIds = new Set([
  ...baseIds,
  ...actual.map(({ id }) => id),
  ...future.map(({ id }) => id),
]);
const lessonIds = new Set(lessons.map(({ lessonId }) => lessonId));

const report = {
  base: {
    count: base.length,
    uniqueIds: unique(base.map(({ id }) => id)),
    duplicateIds: duplicateBaseIds,
  },
  explanations: {
    files: explanationFiles.length,
    count: explanations.length,
    uniqueIds: unique(explanationIds),
    missingBaseIds: [...baseIds].filter((id) => !explanationIds.includes(id))
      .length,
    unknownIds: explanationIds.filter((id) => !baseIds.has(id)).length,
    invalidSchema: explanations.filter((item) =>
      requiredExplanationFields.some((field) => !(field in item)),
    ).length,
    legalReview: explanations.filter(({ needsLegalReview }) => needsLegalReview)
      .length,
    legalReviewWithoutNote: explanations.filter(
      ({ needsLegalReview, reviewNoteRu }) =>
        needsLegalReview && !reviewNoteRu?.trim(),
    ).length,
    legalReviewExamples: explanations
      .filter(({ needsLegalReview }) => needsLegalReview)
      .slice(0, 8)
      .map(({ id, reviewNoteRu }) => ({ id, reviewNoteRu })),
    genericWrongReasons: explanations.filter(({ whyOtherAnswersWrongRu }) =>
      whyOtherAnswersWrongRu?.some(({ reason }) =>
        reason.includes("не соответствует правилу или условию"),
      ),
    ).length,
  },
  update: {
    currentQuestions: actual.length,
    futureQuestions: future.length,
    invalidCurrent: actual.filter(validateQuestion).length,
    invalidFuture: future.filter(validateQuestion).length,
    currentDuplicateIds: actual.length - unique(actual.map(({ id }) => id)),
    futureDuplicateIds: future.length - unique(future.map(({ id }) => id)),
    collisionsWithBase: [...actual, ...future].filter(({ id }) =>
      baseIds.has(id),
    ).length,
    patches: patches.length,
    patchActions: Object.fromEntries(
      [...new Set(patches.map(({ action }) => action))].map((action) => [
        action,
        patches.filter((patch) => patch.action === action).length,
      ]),
    ),
    patchTargetsMissing: patches.filter(({ id }) => !baseIds.has(id)).length,
  },
  textbook: {
    sections: sections.length,
    lessons: lessons.length,
    uniqueLessonIds: unique(lessons.map(({ lessonId }) => lessonId)),
    futureLessons: lessons.filter(({ status }) => status === "future").length,
    mappings: mappings.length,
    uniqueMappedQuestions: unique(mappings.map(({ questionId }) => questionId)),
    unknownMappedQuestions: mappings.filter(
      ({ questionId }) => !allKnownIds.has(questionId),
    ).length,
    unknownPrimaryLessons: mappings.filter(
      ({ primaryLessonId }) => !lessonIds.has(primaryLessonId),
    ).length,
    unknownSecondaryLessons: mappings.filter(({ secondaryLessonIds = [] }) =>
      secondaryLessonIds.some((id) => !lessonIds.has(id)),
    ).length,
  },
};

console.log(JSON.stringify(report, null, 2));
