# Make each lesson cover everything its questions test

Input: `content/facts/in/facts_N.json`, a list of lessons. Each has its current theory (Es/Ru) and ALL exam questions linked to it (Spanish stem, correct answer, explanation).
Output: `content/facts/out/facts_N.json`, an object keyed by lessonId:
```json
{"<lessonId>": {"theoryEs":["..."],"theoryRu":["..."],"factsEs":["..."],"factsRu":["..."]}}
```
Write only that file.

Problem: learners answer questions about facts the lesson never taught. Fix it so that someone who reads ONLY the lesson can answer EVERY linked question correctly.

- **theory**: the foundation, 4–6 clear bullets of up to ~25 words. Keep everything in the current theory (all numbers and exceptions). Add the core rules the questions rely on.
- **facts**: a checklist of short, concrete facts. Write one fact per distinct point the questions test (deduplicate: many questions test the same point). Each fact is at most ~20 words and self-contained, for example "Un peatón que lleva la bicicleta a mano es peatón, no ciclista." Include numbers, ages, distances, exceptions and definitions exactly as the correct answers and explanations state them. Use the correct answers as the source of truth; never invent facts. Don't repeat theory bullets verbatim. Order them logically. Usually 5–20 facts per lesson, depending on how many distinct points there are.
- Spanish must sound natural. Russian must be natural Russian, keeping key Spanish terms in brackets where useful (arcén, glorieta, VMP…). factsEs and factsRu must correspond 1:1.

Before finishing, check each lesson: could every linked question be answered from theory + facts? If not, add what's missing. Then verify the output is valid JSON with every lessonId and reply with one line.
