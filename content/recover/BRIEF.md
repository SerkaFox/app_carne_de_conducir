# Rewriting the permiso B question bank: brief for one batch

You get an input batch `content/recover/in/rec_N.json`. It is a list of OLD questions taken from a third-party app. We may NOT reuse its wording. For each old question, write ONE NEW question of your own that tests the same rule of the Spanish Reglamento General de Circulación (RD 1428/2003 as amended, including **RD 518/2026, in force since 1 October 2026**) and the Ley de Tráfico.

Write the result to `content/recover/out/rec_N.json`: a JSON list in the format below. Write it in parts if needed (for example 25 questions at a time, appending to the list). It must be valid JSON at the end. Do not touch any other file.

## Rules
1. **Own wording.** Write a new question stem, new answer options and a new explanation. Do not copy sentences or distinctive phrases from the old text. Changing the scenario is good, as long as the same rule is tested.
2. **Legally correct as of December 2026.** If the old question reflects a rule that has changed, write the question for the CURRENT rule, or skip it (see 6). Key changes in RD 518/2026 (from 01/10/2026):
   - Outside built-up areas, overtaking cyclists, pedestrians, animals, mopeds or VMP requires at least 20 km/h below the road limit and at least 1.5 m lateral distance. With more than one lane per direction you must change lane completely. A group of cyclists counts as one unit.
   - Emergency corridor in jams on autopista/autovía: with 2 lanes it forms between them; with 3+ lanes the left lane moves left and the rest move right.
   - Snow on autopista/autovía: overtaking is prohibited and you drive in the right lane (with 3+ lanes, also the next one), keeping the left lanes free.
   - Motorcyclists: closed footwear on all roads, gloves on interurban roads.
   - VMP: minimum age 15, helmet, a light or reflector visible at 150 m at night, never on sidewalks, never on autopista/autovía/travesía/interurban roads except on cycle infrastructure.
   - Cyclists: helmet compulsory on interurban roads with NO exceptions (the old exceptions for long climbs and heat are gone). Under-16s wear a helmet everywhere.
   - Rear distance of 5 m behind a cyclist in towns.
   - Seatbelt exemptions in towns removed for taxis, delivery drivers and driving-school instructors. Remaining exemptions: emergency services in towns, ambulance staff attending a patient, and taxis carrying children under 135 cm in the rear seat.
   - Bus with standing passengers: max 80 km/h on any interurban road.
   - Motorhome parking: nothing protrudes, it rests only on its tyres (chocks allowed), no discharging fluids.
   - Connected V-16 beacon mandatory since 01/01/2026; triangles are no longer the warning device for Spanish-registered cars.
   - Generic speed limits: turismos/motos 120 km/h on autopista/autovía and 90 km/h on carretera convencional. In towns: 20 km/h on plataforma única, 30 km/h with one lane per direction, 50 km/h with 2+ lanes per direction.
3. **Exam style.** Three options (A/B/C), exactly one correct, the same tone and difficulty as the official DGT exam. Vary the position of the correct answer; do not always put it first. Avoid "todas son correctas".
4. **Both languages.** Write Spanish (`es`) and Russian (`ru`). Russian is for Russian-speaking learners, so keep Spanish terms in brackets where useful (arcén, glorieta, VMP…).
   - `exp` is the teacher explanation: 2–4 sentences on WHY the answer is correct, citing the rule. It is not a restatement of the answer.
5. **Image.** Check whether the question needs an image (the old `image` field gives a path you can open with the Read tool when the question depends on it: "esta señal", "la imagen", "en esta situación"…). Choose one:
   - `{"type":"sign","code":"R-301","value":50}`: a single sign shown alone. ANY official code of the Spanish Catálogo de señales is allowed (P-xx, R-xxx, S-xxx, also panels like S-860 with a `value` text). The library already draws R-1, R-2, R-101, R-301 (value = km/h), R-305, R-307, R-308, R-400 (value "right"/"left"/"straight"), R-402, R-500, P-1, P-4, P-20, P-50, S-1, S-13 and S-17. Other codes will be added, so DO NOT skip sign questions: use the correct official code and add `"desc"` with a short English description of the sign's look (shape, colours, pictogram), e.g. `{"type":"sign","code":"P-13a","desc":"red-bordered triangle, curve to the right arrow"}`. Never describe the sign's meaning in the question text when an image shows it.
   - `{"type":"scene","seed":<any int>,"prompt":"..."}`: an English prompt for a photorealistic AI image of a Spanish road scene. Describe concretely what is visible (viewpoint, road type, vehicles and their positions, weather). The model CANNOT draw traffic signs, text or precise road markings reliably. So do NOT rely on a sign or on text in the scene. If a sign other than those listed above is essential, put its meaning into the question text instead ("En una vía señalizada con prohibición de adelantar…"), or use `null`.
   - `null`: no image. Use this RARELY: in the real DGT exam almost every question shows a photo. Aim for at least 75% of questions with an image. Even knowledge questions (alcohol, documents, tyres, fatigue…) get a fitting scene: a driver, a car interior, a tyre close-up, a roadside check, a breathalyser test, an ITV station, etc.
6. **Skip** only if the question is obsolete with no current equivalent, or a near-exact duplicate of another question in your batch (same rule AND same scenario). Questions on the same rule from a different angle are NOT duplicates: keep the bank broad. Put it in the output with `"skip": "reason"` and nothing else except `oldId`.
7. Be accurate. If unsure about a legal detail, choose a formulation you are sure about. Never invent figures.

## Output item format
```json
{"id":"own_<oldId>","oldId":"<oldId>","lesson":"<lesson from input>","img":null,"c":1,
 "es":{"q":"...","a":["...","...","..."],"exp":"..."},
 "ru":{"q":"...","a":["...","...","..."],"exp":"..."}}
```
`c` is the 0-based index of the correct answer in `a` (the same in es and ru).

When you finish, run `python3 tools/validate_batch.py content/recover/out/rec_N.json` and fix every reported problem. Then reply with one short line: how many questions you wrote and how many you skipped.

## IMPORTANT for this pass
These questions were SKIPPED earlier. Now NOTHING may be skipped: write a new question for EVERY input item, even if it looks like a duplicate (rephrase it with a different scenario or angle) or depends on a sign (use the official sign code with `desc`). An extra question is better than a missing one. If an old answer looks legally doubtful, write the question about the rule as it stands in December 2026.
Validate with `python3 tools/validate_batch.py content/recover/out/rec_N.json` (it checks against content/recover/in/rec_N.json).
**Answer key:** after you place the correct option at a varied position, re-check every item: `es.a[c]` and `ru.a[c]` must be the option the explanation defends. In the previous pass about 13% of keys were wrong because of shuffling; don't repeat that.
