# QA report (automated, tools/audit.py)

Checked all 864 lessons: JSON parse, required fields, vocabulary counts per level, duplicate vocabulary within a lesson, exercise validity (4 unique options, valid index, blanks, sentence-building multisets), dialogue speakers, listening/roleplay counts, Cyrillic/odd characters, audio links.

## Fixed in this pass
- Correct answer was option (a) in ~99% of multiple-choice and listening questions -> options shuffled, correct positions balanced (25% each).
- 79 Uzbek pronunciation fields that merely repeated the English word now have an Uzbek-Latin respelling (the remaining ones read the same in Uzbek Latin).
- A2_U04_L03 duplicate vocabulary (enough) replaced with 'plenty'.
- B1_U17_L04 dialogue speaker list did not match the lines (Student -> Jamal).
- 6 duplicate lesson titles within a level marked '(Review)'.
- Audio linked in each lesson (listening/reading audio_asset_ref, audio_status=generated).
- Indexes, unit/level files, vocabulary/grammar lists, assessments, AI-tutor data, DOCX/PDF/ZIP rebuilt.

## Known limitations
- Readings: A1 median 48 words, A2 47, B1 61, B2 80, C1 66; some are short for their level.
- Vocabulary is recycled across lessons within a level (94 words appear 6+ times in A1/A2 etc.).
- Audio is synthetic (eSpeak NG).
- Content is AI-generated; no human expert review yet.


## Reading extension (2026-12-07)
671 short readings were lengthened (A1 17, A2 160, B1 189, B2 145, C1 160) to minimum word counts A1 40, A2 60, B1 80, B2 90, C1 90. Reading audio was regenerated for them (audio/*_reading_v2_pNN.zip, manifest and lesson refs updated); older reading mp3 in the original archives are superseded. Reading word counts now (median/min/max): A1 49/40/76, A2 83/65/100, B1 106/81/131, B2 111/90/134, C1 114/99/136. Indexes, DOCX/PDF books and full ZIP rebuilt.

Superseded reading mp3 files (671) were removed from the original audio archives; reading audio now lives only in *_reading_v2 archives.
