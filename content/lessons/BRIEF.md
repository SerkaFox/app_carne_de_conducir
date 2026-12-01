# Rewrite textbook lessons: short, memorable, story-first

Input: `content/lessons/in/lessons_N.json`, a list of lessons with Spanish (Es) and Russian (Ru) fields.
Output: `content/lessons/out/lessons_N.json`, an object keyed by `lessonId`:
```json
{"<lessonId>": {"storyEs":"...","storyRu":"...","theoryEs":["..."],"theoryRu":["..."],
                "examTrapsEs":["..."],"examTrapsRu":["..."],"memoryTipEs":"...","memoryTipRu":"..."}}
```
Write only that file.

People remember through association, interest, humour and a real case, then a quick check. Rewrite each lesson so it is compact and clear, with no wall of text.

- **story (the "case")** is shown AFTER the rule, to anchor it in memory: 2–4 short sentences. A concrete mini-story with a named character (Spanish names such as Javi, Lucía, Pablo, Marta, don Ramón…). It must contain the situation, the mistake (or the right move), and a tangible consequence: a scratched wing, a fine, lost points, the money saved for a gift going to the repair, being late, a grateful pedestrian. Use light, kind humour, never gore. The consequence must match the real rule; never invent sanctions or amounts. Without exact figures, write "una multa" or "puntos".
- **theory** is the FOUNDATION and is shown FIRST, before the story. Keep ALL the rules and facts of the input lesson: every number, age, distance, date, exception and condition. Don't drop content. Remove only filler and repetition. Use 3–5 clear bullets of up to ~25 words each. Never add facts that are not in the input lesson.
- **examTraps**: at most 2 bullets, one line each.
- **memoryTip**: one punchy phrase of at most ~12 words: a rhyme, an image or an association.
- Spanish must sound natural for Spaniards (no references to Russian learners). Russian must sound natural for Russian speakers. You may keep key Spanish terms in brackets (arcén, glorieta, ceda el paso…).
- Lessons whose status is "future" are now in force (since 01/10/2026). Write them as current rules, mentioning "desde el 1 de octubre de 2026" / "с 1 октября 2026" once.

Finish by checking that the output is valid JSON and contains every lessonId of the input. Reply with one line.
