---
title: "Buchkapitel-Template für KI-Kurse"
---

Verwende diese Vorlage, wenn du ein Kapitel für `content/courses/<slug>/books/<buch>/<kapitel>.md` ergänzen willst. Ergänze den konkreten Inhalt, stelle sicher, dass Sprache und Didaktik zu Klasse 6-8 passen.

````markdown
## {{Kapitelüberschrift}}

### Lernziele / Kurzinfo (1–2 Sätze)
- {{Ziel 1 als Aussage}}
- {{Ziel 2 als Aussage}}
- {{Zusätzlicher Kontext (z. B. warum dieses Kapitel wichtig ist)}}

### Inhalt
{{Mehrere Absätze (3–5), gerne mit Zwischenüberschriften, die ein Thema so erklären, dass man es in 10–15 Minuten lesen kann. Nutze Beispiele aus dem Alltag, Visualisierungen in Textform (z.B. „Stell dir ein Datacenter mit…“), und bringe kleine Transferhinweise ein (Kontrolle der Grenzen, Sicherheitsfragen).}}

### Beispiele / Visualisierung
- {{Kurze Illustration oder Beispiel, evtl. mit kleinen Diagrammbeschreibungen}}
- {{Praxisbezug / Schüleraktivität (z. B. Post-it-Reflexion, Partnergespräch, Experiment)}}

### Material / Transfer (optional)
- {{Arbeitsblattidee, Mini-Projekt, Reflexionsfrage}}

### Quiz-Impulse (optional, 60 s)
- MC: {{Frage}} A) {{Antwort}} B) {{Antwort}} C) {{Antwort}} (Antwort: {{Buchstabe}})
- Gap-Fill: {{Satz mit Lücke (Antwort)}}
- Short Answer: {{Frage mit Stichwortantwort}}
````

Hinweis:
1. Nenne immer den Buch- und Kapitelkontext, damit der Text sinnvoll eingebettet wird.
2. Du kannst zusätzliche Formatierungen (Absätze, Tabellen) einbauen, solange sie gültiges Markdown sind.
3. Nach dem Einfügen in die Datei läuft `scripts/markdown_lint.py` am besten, um Formatierungsregeln zu prüfen.
