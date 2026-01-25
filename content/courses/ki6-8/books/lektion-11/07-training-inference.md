## Training vs. Inference – warum das wichtig ist

### Lernziele
- Ich kann erklären, was Training und Inference bedeuten.
- Ich nenne mindestens zwei Gründe, warum Training viel Energie braucht.
- Ich weiß, was passiert, wenn Datacenter keinen Strom haben.

### Kerninhalt
Training ist der aufwändige Teil: Hier schaut die KI viele Milliarden Daten (Texte, Bilder, Videos) an. Tausende NVIDIA- oder AMD-GPUs arbeiten Wochen oder Monate zusammen. Die Chips, die diese GPUs antreiben, sind die gleichen, die wir in der Kette von Sand bis zum Datacenter beschrieben haben. Das bedeutet: Wenn bei ASML oder im Packaging Engpässe auftreten, dauert das Training länger.

Stell dir vor, KI ist einfach eine riesige Tabelle (Matrix) voller Zahlen. Jeder Eintrag steht für ein Gewicht in einem Netz. Beim Training verschiebst du diese Zahlen immer wieder – mal ein bisschen größer, mal ein bisschen kleiner – damit die KI lernt, deine Frage richtig zu beantworten. Dein Gehirn macht etwas Ähnliches, wenn du wiederholt ein Wort lernst und das Signal zwischen Neuronen aussendest, um das Muster zu stärken.

Während des Trainings ändern sich die Zahlen in der KI ständig. Forschende bezahlen Millionen für Strom und Kühlung, denn ein ganzes Rechenzentrum braucht viel Energie wie eine kleine Stadt. Ist nicht genug Strom verfügbar (z. B. wenn Kraftwerke gewartet werden oder es zu heiß ist), muss das Training pausieren.

Inference passiert, wenn du selbst in einer App oder auf einer Website mit Grok, ChatGPT oder einem anderen Modell chattest. Das fertige Modell ist schon trainiert – jetzt läuft es live und beantwortet deine Fragen in Sekunden. Jede deiner Fragen wird auf einer GPU berechnet, aber es reicht oft eine einzelne Karte oder sogar dein Handy.

### Beispiele & Vergleich
- Vergleich: Training = Marathonlauf (lange Vorbereitung, viel Energie, selten); Inference = Sprint (kurze Antwort, passiert oft).
- Beispiel aus der Lektion: Während TSMC neue H200-Chips ausliefert, wartet ein Trainingsteam auf weitere GPUs. Inference dagegen nutzt die vorhandenen Chips bereits für Chats mit Schüler:innen.

### Transfer
- Diskutiert: Welche Folgen hat es, wenn Japan oder Taiwan die Chips verzögern? Was bedeutet das für die Antwortzeiten von KI?
- Denkt nach: Wie könnt ihr selbst dafür sorgen, dass Inference weniger Energie braucht (z. B. klare Fragen statt endloser Chats)?

### Quiz-Impulse
- MC: Was braucht mehr Strom? A) Training B) Inference C) Beide gleich (Antwort: A).  
- Gap-Fill: Training lernt aus vielen ____ (Antwort: Daten).  
- Short Answer: Nenne den Unterschied zwischen Training und Inference in einem Satz.
