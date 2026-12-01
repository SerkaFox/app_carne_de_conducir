# Coverage check: can every question be answered from its lesson?

Input: `content/cover/in/cover_N.json`, a list of lessons, each with its theory (Es), its exam facts (factsEs/factsRu) and ALL its questions (stem, correct answer, explanation).
For EACH question, check whether a learner who read only theory + facts could pick the correct answer with confidence. If not, write the missing fact(s).

Output: `content/cover/out/cover_N.json`, an object keyed by lessonId with only the NEW facts to add:
```json
{"<lessonId>": {"addEs":["..."],"addRu":["..."],"uncovered":3,"checked":25}}
```
- New facts follow the same style as the existing ones: short (at most ~20 words), concrete, self-contained, with numbers and exceptions exactly as the correct answer and explanation state them. Never invent anything.
- Don't repeat facts that already exist. One fact may cover several questions.
- addEs and addRu correspond 1:1. Russian is natural Russian with Spanish key terms in brackets where useful.
- Include every lesson, even with empty lists, and report `checked` (number of questions) and `uncovered` (how many needed a new fact).
Write only your output file. Reply with one line: total checked, total uncovered, facts added.
