# LLM-Quiz-Template (Mathe 6)

Diese Vorlage kannst du direkt einem LLM geben, um neue Quizfragen zu generieren. Halte dich an die Struktur, damit das Ergebnis leicht in Moodle kopiert werden kann.

## Kontext
- Zielgruppe: Mathematik, 6. Klasse (Gymnasium/Sekundarstufe I).
- Lernziel: z. B. Bruchrechnung, Terme, Geometrie etc. (je nach Fokus der einzelnen Frage).
- Format: Verwende `Multichoice` (mit vier Optionen) oder `Short Answer`.

## Prompt-Grundgeruest
```
Du bist ein Mathematik-Lehrer. Erstelle eine Frage fuer Klasse 6 zu {{THEMA}}.
- Typ: {{TYPE}} (Multichoice oder Short Answer)
- Schwierigkeitsgrad: {{SCHWIERIGKEIT}} (einfach/mittel)
- Antwortformat: {{ANTWORTFORMAT}} (z. B. Dezimalzahl, Bruch, Text)
- Kontext: {{KONTEXTTEXT}} (Kurze Geschichte/Situation)

Ausgabe:
1. Frage (Klartext)
2. Bei Multichoice: vier Antworten, markiere die richtige
3. Bei Short Answer: liste moegliche korrekte Schreibweisen (z. B. 1/2 oder 0,5)
4. Kurze Erlaeuterung, warum die Antwort stimmt
```

## Beispiel (Multichoice)
- Thema: Flächeninhalt Rechteck
- Typ: Multichoice
- Antwortformat: Ganzzahl

**LLM-Antwort**:
```
Frage: Ein Rechteck ist 8 cm breit und 5 cm hoch. Wie groß ist die Fläche?
A) 13 cm²
B) 35 cm² (korrekt)
C) 40 cm²
D) 45 cm²
Erläuterung: Fläche = Breite × Höhe = 8 × 5 = 40 cm², aber 35 cm² ist falsch.
```

## Beispiel (Short Answer)
```
Frage: Wandle 3/4 in eine Dezimalzahl um.
Antwort: 0,75 oder 0.75
Erläuterung: Division 3 ÷ 4 = 0,75.
```

## Integration in Moodle
1. Kopiere Fragen in die entsprechenden Quiz-Aktivitäten (z. B. neue Quiz-Bank oder Inline-Quiz im Kurs).
2. Gib im Abschnitt "Lektion 25" den Prompt, den du verwendet hast, inkl. LLM-Version.
3. Dokumentiere alternative Formate (z. B. vereinfachte Brüche) im Kapiteltext.

## Manuelle GIFT-Erstellung
1. Nutze die Vorlage oben (Multichoice/Short Answer) und generiere mit deinem LLM möglichst unterschiedliche Aufgaben.
2. Speichere jede Frage als eigener GIFT-Block mit `::Name:: ... { ... }` und halte mindestens eine Leerzeile zwischen den Blöcken.
3. Pflanze die Datei unter `content/courses/<slug>/quizzes/manual/<quiz-slug>/questions.gift`.
4. Ergänze ein `intro.md` für den Quiz-Block, damit Moodle den Kontext versteht.
5. Vor dem Import: `scripts/check_gift_files.py [Pfad|--fix]` stellt sicher, dass alle Blöcke korrekt getrennt sind.
6. Optional: dokumentiere den verwendeten Prompt in `Lektion 25` oder als Kommentar im GIFT-File — so bleiben LLM-Version und Parameter nachvollziehbar.

## Hinweis
Damit die Inhalte beim automatischen Lauf erhalten bleiben, speichere sie unter `content/courses/mathe6/books/lektion-25/` oder `sections/25-llm-quizsammlung.md`. Diese Dateien werden vom Generator nicht überschrieben.
