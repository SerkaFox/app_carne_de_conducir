# Answer-key audit

Check every question in the given batch files (`content/batches/out/batch_NN.json`; skip items that have `"skip"`).
For each question, `c` is the 0-based index of the correct answer in `es.a` (and `ru.a`). The explanation `es.exp` says why the answer is right.

Find every question where `c` points to the WRONG option, that is, where the option at index c contradicts the explanation and/or Spanish traffic law, while another option is the right one. Also flag questions where two options are both correct, or none is.

Output: `content/audit/out/audit_K.json`, a JSON list with only the problem items:
```json
[{"id":"own_...","file":"batch_NN.json","c_new":1,"reason":"short reason"}]
```
Use `"c_new": null` when the question is broken beyond a simple index fix (two right answers, none right).
Be careful and concrete: read the stem, all 3 options and the explanation. Do NOT modify the batch files. Write only your output file. Reply with one line: how many checked, how many flagged.
