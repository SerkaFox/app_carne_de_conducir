import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const projectRoot = path.resolve(
  path.dirname(fileURLToPath(import.meta.url)),
  "..",
);
const integrationRoot = path.join(projectRoot, "integration", "gotovo");
const dataRoot = path.join(projectRoot, "assets", "data");
const textbookAssetRoot = path.join(projectRoot, "assets", "textbook");

function walk(root) {
  return fs.readdirSync(root, { withFileTypes: true }).flatMap((entry) => {
    const filename = path.join(root, entry.name);
    return entry.isDirectory() ? walk(filename) : [filename];
  });
}

function readJsonl(filename) {
  return fs
    .readFileSync(filename, "utf8")
    .split(/\r?\n/)
    .filter((line) => line.trim())
    .map(JSON.parse);
}

function writeJson(filename, value) {
  fs.writeFileSync(filename, `${JSON.stringify(value)}\n`, "utf8");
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
  fs.readFileSync(path.join(dataRoot, "questions_b.json"), "utf8"),
);
const explanations = files
  .filter(
    (filename) =>
      filename.endsWith(".jsonl") && filename.includes("обработано_"),
  )
  .sort()
  .flatMap(readJsonl);
const explanationById = new Map();
for (const item of explanations) {
  if (!explanationById.has(item.id)) explanationById.set(item.id, item);
}

const currentDelta = readJsonl(
  findOne("permiso_B_delta_2026_actual.jsonl"),
);
const futureDelta = readJsonl(
  findOne("permiso_B_delta_2026_future_2026-10-01.jsonl"),
);
const patches = readJsonl(findOne("permiso_B_patch_existing_2026.jsonl"));
const patchById = new Map(patches.map((item) => [item.id, item]));
const mappings = readJsonl(
  findOne("question_lesson_map_all_for_study.jsonl"),
);
const mappingById = new Map();
for (const mapping of mappings) {
  if (!mappingById.has(mapping.questionId)) {
    mappingById.set(mapping.questionId, mapping);
  }
}

function enrich(question) {
  const explanation = explanationById.get(question.id);
  const mapping = mappingById.get(question.id);
  const patch = patchById.get(question.id);
  return {
    ...question,
    teacherExplanationRu: explanation?.teacherExplanationRu ?? null,
    whyOtherAnswersWrongRu: explanation?.whyOtherAnswersWrongRu ?? [],
    reasoningStepsRu: explanation?.reasoningStepsRu ?? [],
    memoryTipRu: explanation?.memoryTipRu ?? null,
    keyTermsEsRu: explanation?.keyTermsEsRu ?? [],
    needsLegalReview: explanation?.needsLegalReview ?? false,
    reviewNoteRu: explanation?.reviewNoteRu ?? null,
    primaryLessonId: mapping?.primaryLessonId ?? null,
    secondaryLessonIds: mapping?.secondaryLessonIds ?? [],
    patchAction: patch?.action ?? null,
    patchReasonRu: patch?.reasonRu ?? null,
  };
}

function normalizeDelta(item, status, effectiveFrom = null) {
  const mapping = mappingById.get(item.id);
  return {
    id: item.id,
    category: "B",
    question: item.questionEs,
    answers: item.answersEs.map(({ text }) => text),
    correctIndex: item.correctIndex,
    explanation: item.existingExplanationEs || null,
    image: item.image || null,
    source: {
      kind: "official-material-derived",
      version: "2026-08-14",
    },
    status,
    effectiveFrom,
    teacherExplanationRu: null,
    whyOtherAnswersWrongRu: [],
    reasoningStepsRu: [],
    memoryTipRu: null,
    keyTermsEsRu: [],
    needsLegalReview: false,
    reviewNoteRu: null,
    primaryLessonId: mapping?.primaryLessonId ?? null,
    secondaryLessonIds: mapping?.secondaryLessonIds ?? [],
    patchAction: null,
    patchReasonRu: null,
  };
}

const deduplicatedBase = [];
const seen = new Set();
for (const question of base) {
  if (seen.has(question.id)) continue;
  seen.add(question.id);
  deduplicatedBase.push(enrich(question));
}

const examBase = deduplicatedBase.filter(
  (question) => !patchById.has(question.id),
);
const currentQuestions = [
  ...examBase,
  ...currentDelta.map((question) => normalizeDelta(question, "current")),
];
const futureQuestions = futureDelta.map((question) =>
  normalizeDelta(question, "future", "2026-10-01"),
);

const lessons = readJsonl(findOne("lessons_all_for_study.jsonl"));
const glossary = readJsonl(findOne("glossary_es_ru.jsonl"));
const modernSigns = readJsonl(findOne("modern_signs_2025.jsonl"));
const sections = JSON.parse(fs.readFileSync(findOne("sections.json"), "utf8"));
const sources = JSON.parse(fs.readFileSync(findOne("sources.json"), "utf8"));
const examPolicy = JSON.parse(
  fs.readFileSync(findOne("exam_policy.json"), "utf8"),
);

fs.mkdirSync(dataRoot, { recursive: true });
fs.mkdirSync(textbookAssetRoot, { recursive: true });
writeJson(path.join(dataRoot, "questions_b_current.json"), currentQuestions);
writeJson(path.join(dataRoot, "questions_b_future.json"), futureQuestions);
writeJson(path.join(dataRoot, "textbook_sections.json"), sections);
writeJson(path.join(dataRoot, "textbook_lessons.json"), lessons);
writeJson(path.join(dataRoot, "textbook_glossary.json"), glossary);
writeJson(path.join(dataRoot, "textbook_modern_signs.json"), modernSigns);
writeJson(path.join(dataRoot, "textbook_sources.json"), sources);
writeJson(path.join(dataRoot, "textbook_exam_policy.json"), examPolicy);

const textbookRoot = path.dirname(findOne("lessons_all_for_study.jsonl"));
fs.cpSync(path.join(textbookRoot, "assets"), textbookAssetRoot, {
  recursive: true,
  force: true,
});

const manifest = {
  generatedAt: new Date().toISOString(),
  baseInput: base.length,
  baseUnique: deduplicatedBase.length,
  excludedByPatch: patches.length,
  currentAdded: currentDelta.length,
  currentExamQuestions: currentQuestions.length,
  futureQuestions: futureQuestions.length,
  explanations: explanationById.size,
  explanationsNeedingReview: [...explanationById.values()].filter(
    ({ needsLegalReview }) => needsLegalReview,
  ).length,
  sections: sections.length,
  lessons: lessons.length,
};
writeJson(path.join(dataRoot, "integrated_manifest.json"), manifest);
console.log(JSON.stringify(manifest, null, 2));
