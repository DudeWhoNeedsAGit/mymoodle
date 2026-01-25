# Mathe-Hacks & Speed-Computing

Willkommen in der Trickkiste! Hier lernst du, wie du schneller rechnest, Fehler frueh erkennst und wie ein Profi mit Zahlen jonglierst. Diese Tricks helfen dir in vielen Kapiteln des Kurses.

## 1. Der Checksummen-Trick (Quersumme)

Relevant fuer: L01, L02, L03

Die Quersumme ist eine Geheimwaffe, um Rechenfehler bei Addition oder Multiplikation zu entdecken.

Was ist das?
- Addiere alle Ziffern einer Zahl.
- Wenn dabei eine zweistellige Zahl entsteht, addiere deren Ziffern weiter, bis eine einzelne Ziffer uebrig bleibt.

Beispiel:
- Quersumme von `456`: `4+5+6 = 15` -> `1+5 = 6`

Der Hack (schneller Check):
- Bei einer Multiplikation passt oft: Quersumme(Ergebnis) = Quersumme(Quersumme(Faktor 1) * Quersumme(Faktor 2)).

Check-Beispiel:
- `12 * 13 = 156`
- Quersummen: `12 -> 1+2 = 3` und `13 -> 1+3 = 4`
- Produkt der Quersummen: `3 * 4 = 12` -> Quersumme `1+2 = 3`
- Quersumme Ergebnis: `156 -> 1+5+6 = 12` -> `1+2 = 3` (passt)

Wichtig:
- Das ist ein Schnelltest. Wenn es nicht passt, ist fast sicher ein Fehler drin. Wenn es passt, ist es sehr wahrscheinlich richtig, aber nicht zu 100%.

## 2. Blitz-Multiplikation mit 5, 11 und 25

Relevant fuer: L02, L03, L14

Mal 5:
- Halbiere die Zahl und haenge eine `0` an (oder verschiebe das Komma um eine Stelle nach rechts, wenn du halbierst).
- Beispiel: `42 * 5`: `42 : 2 = 21` -> `210`

Mal 11 (zweistellige Zahl):
- Addiere die beiden Ziffern und schreibe die Summe in die Mitte.
- Beispiel: `35 * 11`: `3` und `5`, Mitte `3+5=8` -> `385`

Mal 25:
- Teile die Zahl durch `4` und haenge zwei Nullen an (weil `25 = 100 : 4`).
- Beispiel: `16 * 25`: `16 : 4 = 4` -> `400`

## 3. Komma-Schieben bei 10, 100, 1000

Relevant fuer: L04, L08, L10

Statt muehsam schriftlich zu rechnen, verschiebe das Komma:
- Multiplikation mit `10/100/1000`: Komma nach rechts (Zahl wird groesser).
- Division durch `10/100/1000`: Komma nach links (Zahl wird kleiner).

Beispiel:
- `12,5 : 100 = 0,125` (zwei Stellen nach links)

## 4. Brueche im Kopf: Das "V-Modell" fuer Anteile

Relevant fuer: L07, L09, L14

Wenn du den Anteil einer Zahl berechnen musst (z.B. `3/4` von `20`):
1. Unten teilen: `20 : 4 = 5`
2. Oben malnehmen: `5 * 3 = 15`

Merkregel:
- Teile durch den Nenner, mal den Zaehler.

## 5. Das Gegenzahl-Prinzip bei Schulden

Relevant fuer: L05, L06

Wenn du mit negativen Zahlen rechnest, stell dir ein Thermometer oder ein Konto vor. Ein guter Hack dazu:
- Minus Minus wird Plus: `-(-5)` ist dasselbe wie `+5`.

Merksatz:
- Denk das Minuszeichen als "Befehl zur Umkehrung": Wenn du "Rueckwaerts" umkehrst, gehst du "Vorwaerts".
