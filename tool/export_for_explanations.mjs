import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const scriptDirectory = path.dirname(fileURLToPath(import.meta.url));
const projectRoot = path.resolve(scriptDirectory, "..");
const sourceFile = path.join(
  projectRoot,
  "assets",
  "data",
  "questions_b.json",
);
const outputRoot = path.join(
  projectRoot,
  "Tanya_en_Coche_вопросы_для_объяснений",
);
const chunksRoot = path.join(outputRoot, "пакеты_по_50");
const outputFile = path.join(outputRoot, "questions_permiso_B.jsonl");
const questions = JSON.parse(fs.readFileSync(sourceFile, "utf8"));

fs.mkdirSync(chunksRoot, { recursive: true });

function exportRecord(question) {
  return {
    id: question.id,
    questionEs: question.question,
    answersEs: question.answers.map((text, index) => ({
      label: String.fromCharCode(65 + index),
      text,
    })),
    correctIndex: question.correctIndex,
    correctLabel: String.fromCharCode(65 + question.correctIndex),
    correctAnswerEs: question.answers[question.correctIndex],
    existingExplanationEs: question.explanation ?? "",
    image: question.image,
  };
}

const records = questions.map(exportRecord);
fs.writeFileSync(
  outputFile,
  `${records.map((record) => JSON.stringify(record)).join("\n")}\n`,
  "utf8",
);

const prompt = `Ты — терпеливый преподаватель испанской автошколы и редактор учебника ПДД Испании.
Обработай каждый входной JSON-объект отдельно. Не меняй id и не меняй указанный correctAnswerEs.
Если исходный вопрос выглядит устаревшим или правильный ответ сомнителен по состоянию на 2026 год, не выдумывай: поставь needsLegalReview=true и кратко укажи причину в reviewNoteRu.

Верни ТОЛЬКО JSONL: один однострочный JSON-объект на каждый входной вопрос, в том же порядке, без Markdown и без вводного текста.

Обязательная схема каждой строки:
{"id":"исходный id","teacherExplanationRu":"Подробное объяснение правила простым русским языком: почему правильный ответ верен.","whyOtherAnswersWrongRu":[{"label":"A","reason":"Почему этот вариант верен или неверен"}],"reasoningStepsRu":["Как распознать условие","Как применить правило","Как выбрать ответ"],"memoryTipRu":"Короткая подсказка для запоминания","keyTermsEsRu":[{"es":"термин","ru":"перевод"}],"needsLegalReview":false,"reviewNoteRu":""}

Требования:
1. Объясняй правило, а не букву ответа.
2. Разбирай каждый предложенный вариант A/B/C и объясняй, почему он подходит или не подходит.
3. Пиши понятно для русскоязычной ученицы, которая готовится к permiso B в Испании.
4. Сохраняй важные испанские термины и давай их перевод.
5. Не добавляй фактов, которых не можешь уверенно подтвердить.
6. Для чисел, скоростей, дистанций, знаков, алкоголя, V-16 и изменений законодательства особенно тщательно отмечай сомнения через needsLegalReview.
`;

fs.writeFileSync(path.join(outputRoot, "ИНСТРУКЦИЯ_ДЛЯ_CHATGPT.txt"), prompt, "utf8");

const chunkSize = 50;
for (let start = 0; start < records.length; start += chunkSize) {
  const chunk = records.slice(start, start + chunkSize);
  const number = String(start / chunkSize + 1).padStart(2, "0");
  const end = start + chunk.length;
  const filename = `permiso_B_${number}_вопросы_${String(start + 1).padStart(4, "0")}-${String(end).padStart(4, "0")}.jsonl`;
  fs.writeFileSync(
    path.join(chunksRoot, filename),
    `${chunk.map((record) => JSON.stringify(record)).join("\n")}\n`,
    "utf8",
  );
}

const readme = `Tanya en Coche — вопросы permiso B для подробных объяснений

Содержимое:
- questions_permiso_B.jsonl — все ${records.length} вопросов одним файлом.
- пакеты_по_50 — ${Math.ceil(records.length / chunkSize)} небольших файлов для последовательной загрузки в ChatGPT.
- ИНСТРУКЦИЯ_ДЛЯ_CHATGPT.txt — готовое задание для модели.

Как работать:
1. Открой новый чат ChatGPT.
2. Приложи ИНСТРУКЦИЯ_ДЛЯ_CHATGPT.txt и один файл из папки пакеты_по_50.
3. Попроси выполнить инструкцию и вернуть результат файлом JSONL.
4. Сохраняй результаты, не меняя имена исходных пакетов, добавляя суффикс _result.
5. После обработки всех пакетов передай папку результатов для автоматической проверки и интеграции.

Важно: правильный ответ уже указан полями correctIndex, correctLabel и correctAnswerEs. Модель не должна самовольно менять его; сомнения отмечаются needsLegalReview=true.
`;
fs.writeFileSync(path.join(outputRoot, "README.txt"), readme, "utf8");

console.log(
  JSON.stringify({
    outputRoot,
    questions: records.length,
    chunks: Math.ceil(records.length / chunkSize),
  }),
);
