## GIFT parsing quirks

- When a feedback line uses `#` and then contains a literal `=` (e.g. `#Richtig! ... = 8,60€`), the GIFT importer can duplicate the choice because the parser thinks there is another answer entry. Always escape equals inside feedback by replacing `=` with `\=` after the first `#`.  
- Use `scripts/gift_lint.py` (with `--fix`) to scan/fix files; it now reports lines needing escaping and updates the file automatically.  
- After import run `CLEAN_DUPLICATE_ANSWERS=1` so any remaining duplicates (e.g. due to weird punctuation) are removed from `mdl_question_answers`.
  
