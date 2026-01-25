One shot examples:
Target: Mathe 6 - Lektion 14: A14 Dreisatz

// 1. Multiple Choice (Klassisch)
::L14_Typ1_MC:: 5 kg Äpfel kosten 10 €. Wie viel kosten 2 kg? {
    =4 € #Richtig: 1 kg kostet 2 €, also 2 kg = 4 €.
    ~5 € #Falsch: Das wäre der Preis für 2,5 kg.
    ~2 € #Falsch: Das ist der Preis für nur 1 kg.
    ~8 € #Falsch: Das wäre der Preis für 4 kg.
}

// 2. Kurzantwort (Short Answer)
::L14_Typ2_SA:: Ein Auto verbraucht 6 Liter Benzin auf 100 km. Wie viele Liter werden für eine Strecke von 350 km benötigt? {=21 #Rechnung: 6 * 3,5 = 21}

// 3. Wahr/Falsch (True/False)
::L14_Typ3_TF:: Wenn 3 Arbeiter 6 Stunden für eine Aufgabe brauchen, benötigen 6 Arbeiter (bei gleichem Tempo) 12 Stunden. {FALSE #Falsch: Das ist ein antiproportionaler Dreisatz. Mehr Arbeiter brauchen weniger Zeit (3 Stunden).}

// 4. Numerische Antwort (mit Toleranzbereich)
// Erlaubt kleine Abweichungen, nützlich bei Rundungen
::L14_Typ4_Num:: Ein Drucker benötigt für 45 Seiten genau 1,5 Minuten. Wie viele Sekunden braucht er für eine einzige Seite? {=2:0.1 #2 Sekunden ist exakt, 0.1 ist die Toleranz.}

// 5. Zuordnung (Matching)
::L14_Typ5_Match:: Ordne die Preise den entsprechenden Mengen zu (Basis: 4 € pro kg). {
    =500g -> 2 €
    =250g -> 1 €
    =2kg   -> 8 €
    =1,5kg -> 6 €
}

// 6. Fehlendes Wort (Cloze/Missing Word)
::L14_Typ6_MW:: Beim proportionalen Dreisatz gilt das Prinzip: Je mehr von der einen Größe, desto {=mehr ~weniger} von der anderen Größe.

Generate 24 exercises each for the following topics in GIFT(General Import Format Template) format in the best possible way to learn the topics with full variety of GIFT question types:

- When writing feedback you must escape literal `=` signs that appear after `#` so Moodle doesn’t treat them as additional answer delimiters; see `docs/gift-parsing.md` and run `scripts/gift_lint.py --fix` to auto-escape them.

Your target courses:
