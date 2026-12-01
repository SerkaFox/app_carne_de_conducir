# Illustration pass

Input: `content/illus/in/illus_NN.json`, a list of finished exam questions (Spanish) that have no image yet.
Output: `content/illus/out/illus_NN.json`, a JSON object mapping each question `id` to an image spec. Write ONLY that file.

In the real DGT exam almost every question shows a picture. Give EVERY question an image spec, except pure definitions where no picture makes sense (at most 1 in 10). For those, use `null`.

Image spec options:
- `{"type":"sign","code":"<official Spanish sign code>","value":<optional>,"desc":"<short English look description>"}`
  Use this when the question is about a specific sign, so the image must show that sign. If the stem currently names or describes the sign in words, add `"stem_es"` and `"stem_ru"`: rewritten stems that say «esta señal» / «этот знак» instead of naming it. Keep everything else identical.
- `{"type":"scene","seed":<int>,"prompt":"<English prompt>"}`: a photorealistic scene in Spain that fits the question. Describe the viewpoint (driver's view, elevated view, side view, close-up), the road type, vehicles and people and their positions, weather and time of day. The image model CANNOT render traffic signs, text, numbers or precise markings, so never rely on them. The image must NOT give away the answer, and must not contradict the question.
  Good ideas for knowledge questions: a driver at the wheel, a car interior or dashboard, a tyre close-up, a police breathalyser check at the roadside, an ITV inspection station, a petrol station, a parked car, a child seat in a back seat, a motorcyclist with gear, a cyclist on a rural road, night driving, fog or rain, a tunnel entrance, a level crossing, a roundabout seen from above.
- `null`: no image.

When done, verify that the output is valid JSON and contains every input id. Reply with one line: the number of sign, scene and null specs.
