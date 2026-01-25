#!/usr/bin/env python3
import argparse
import json
import os
import random
from typing import List, Dict

BASE_DIR = os.path.abspath(os.path.join(os.path.dirname(__file__), '..'))
COURSE_DIR = os.path.join(BASE_DIR, 'content', 'courses', 'mathe6')
MANIFEST_PATH = os.path.join(COURSE_DIR, 'manifest.json')
QUIZ_DIR = os.path.join(COURSE_DIR, 'quizzes')

MODULES = [
    (1, 'A1', 'Zahlverstaendnis (Natuerliche Zahlen)'),
    (2, 'A2', 'Rechnen (Natuerliche Zahlen)'),
    (3, 'A3', 'Schriftliches Rechnen'),
    (4, 'A4', 'Groessen: Geld, Laenge, Gewicht, Zeit'),
    (5, 'A5', 'Zahlverstaendnis (Ganze Zahlen)'),
    (6, 'A6', 'Rechnen (Ganze Zahlen)'),
    (7, 'A7', 'Brueche, Anteile, Prozente'),
    (8, 'A8', 'Brueche und Dezimalschreibweise'),
    (9, 'A9', 'Rechnen mit Bruechen'),
    (10, 'A10', 'Rechnen mit Dezimalzahlen'),
    (11, 'A11', 'Rechenausdruecke'),
    (12, 'A12', 'Terme und Gleichungen'),
    (13, 'A13', 'Abhaengigkeiten und Diagramme'),
    (14, 'A14', 'Dreisatz'),
    (15, 'B1', 'Symmetrie'),
    (16, 'B2', 'Geometrische Grundbegriffe und Figuren'),
    (17, 'B3', 'Flaecheneinheiten'),
    (18, 'B4', 'Flaecheninhalt und Umfang'),
    (19, 'B5', 'Koerper'),
    (20, 'B6', 'Rauminhalt von Koerpern'),
    (21, 'B7', 'Winkel messen und zeichnen'),
    (22, 'B8', 'Figuren und Winkel'),
    (23, 'B9', 'Kreis: Umfang und Flaecheninhalt'),
    (24, 'B10', 'Massstab'),
]


def mc(name: str, text: str, correct: str, wrong: List[str]) -> Dict:
    options = [correct] + wrong
    random.shuffle(options)
    answers = []
    for opt in options:
        answers.append({'text': opt, 'fraction': 1 if opt == correct else 0})
    return {
        'type': 'multichoice',
        'name': name,
        'text': text,
        'single': True,
        'answers': answers,
    }


def tf(name: str, text: str, answer: bool) -> Dict:
    return {
        'type': 'truefalse',
        'name': name,
        'text': text,
        'answer': answer,
    }


def sa(name: str, text: str, answers: List[str]) -> Dict:
    return {
        'type': 'shortanswer',
        'name': name,
        'text': text,
        'answers': [{'text': a} for a in answers],
    }


def format_decimal(value: float) -> List[str]:
    text = f"{value:.2f}".rstrip('0').rstrip('.')
    if '.' in text:
        comma = text.replace('.', ',')
        return [comma, text]
    return [text]

def simplify_fraction(num: int, den: int) -> (int, int):
    a, b = abs(num), abs(den)
    while b:
        a, b = b, a % b
    g = a if a != 0 else 1
    return num // g, den // g

def fraction_answers(num: int, den: int) -> List[str]:
    simp_num, simp_den = simplify_fraction(num, den)
    answers = [f"{num}/{den}"]
    if (simp_num, simp_den) != (num, den):
        answers.append(f"{simp_num}/{simp_den}")
    return answers


def unique_add(questions: List[Dict], seen: set, q: Dict) -> None:
    key = (q.get('type'), q.get('text'))
    if key in seen:
        return
    seen.add(key)
    questions.append(q)


def fill_to_count(questions: List[Dict], count: int) -> List[Dict]:
    if not questions:
        return questions
    while len(questions) < count:
        questions.append(random.choice(questions))
    return questions[:count]


def gen_a1(count: int) -> List[Dict]:
    questions = []
    seen = set()
    attempts = 0
    max_attempts = count * 20
    while len(questions) < count and attempts < max_attempts:
        attempts += 1
        a = random.randint(10_000, 900_000)
        b = random.randint(10_000, 900_000)
        if a == b:
            continue
        bigger = max(a, b)
        q1 = mc('A1-1', f"Welche Zahl ist groesser: {a} oder {b}?", str(bigger), [str(a + 1), str(a - 1), str(bigger + 10)])
        unique_add(questions, seen, q1)

        n = random.randint(10_000, 999_999)
        rounded = int(round(n, -3))
        q2 = sa('A1-2', f"Runde {n} auf Tausender.", [f"{rounded}"])
        unique_add(questions, seen, q2)

        n = random.randint(10_000, 999_999)
        digit_pos = random.choice(['Zehner', 'Hunderter', 'Tausender'])
        pos_map = {'Zehner': 1, 'Hunderter': 2, 'Tausender': 3}
        digit = (n // (10 ** pos_map[digit_pos])) % 10
        q3 = sa('A1-3', f"Welche Ziffer steht an der {digit_pos}-Stelle von {n}?", [str(digit)])
        unique_add(questions, seen, q3)
    return fill_to_count(questions, count)


def gen_a2(count: int) -> List[Dict]:
    questions = []
    seen = set()
    attempts = 0
    max_attempts = count * 20
    while len(questions) < count and attempts < max_attempts:
        attempts += 1
        a = random.randint(100, 900)
        b = random.randint(100, 900)
        q1 = sa('A2-1', f"Berechne {a} + {b}.", [str(a + b)])
        unique_add(questions, seen, q1)

        a = random.randint(200, 999)
        b = random.randint(10, 199)
        q2 = sa('A2-2', f"Berechne {a} - {b}.", [str(a - b)])
        unique_add(questions, seen, q2)

        a = random.randint(20, 200)
        b = random.randint(2, 9)
        correct = a * b
        wrong = [str(correct + b), str(correct - a), str(correct + 10)]
        q3 = mc('A2-3', f"Berechne {a} * {b}.", str(correct), wrong)
        unique_add(questions, seen, q3)
    return fill_to_count(questions, count)


def gen_a3(count: int) -> List[Dict]:
    questions = []
    seen = set()
    attempts = 0
    max_attempts = count * 20
    while len(questions) < count and attempts < max_attempts:
        attempts += 1
        a = random.randint(200, 900)
        b = random.randint(20, 90)
        q1 = sa('A3-1', f"Berechne {a} * {b}.", [str(a * b)])
        unique_add(questions, seen, q1)

        b = random.randint(2, 9)
        q = random.randint(50, 200)
        a = b * q
        q2 = sa('A3-2', f"Berechne {a} : {b}.", [str(q)])
        unique_add(questions, seen, q2)

        a = random.randint(1_000, 9_000)
        b = random.choice([10, 100, 1000])
        q3 = sa('A3-3', f"Berechne {a} : {b}.", format_decimal(a / b))
        unique_add(questions, seen, q3)
    return fill_to_count(questions, count)


def gen_a4(count: int) -> List[Dict]:
    questions = []
    seen = set()
    attempts = 0
    max_attempts = count * 20
    while len(questions) < count and attempts < max_attempts:
        attempts += 1
        km = random.randint(1, 9)
        meters = km * 1000
        q1 = sa('A4-1', f"Wandle {km} km in Meter um.", [str(meters)])
        unique_add(questions, seen, q1)

        grams = random.randint(200, 9000)
        kg = grams / 1000
        q2 = sa('A4-2', f"Wandle {grams} g in kg um.", format_decimal(kg))
        unique_add(questions, seen, q2)

        hours = random.randint(1, 3)
        minutes = random.randint(10, 50)
        total = hours * 60 + minutes
        q3 = sa('A4-3', f"Wie viele Minuten sind {hours} h {minutes} min?", [str(total)])
        unique_add(questions, seen, q3)
    return fill_to_count(questions, count)


def gen_a5(count: int) -> List[Dict]:
    questions = []
    seen = set()
    attempts = 0
    max_attempts = count * 20
    while len(questions) < count and attempts < max_attempts:
        attempts += 1
        a = random.randint(-20, 20)
        b = random.randint(-20, 20)
        if a == b:
            continue
        correct = a if a > b else b
        q1 = mc('A5-1', f"Welche Zahl ist groesser: {a} oder {b}?", str(correct), [str(correct - 1), str(correct + 2), str(-correct)])
        unique_add(questions, seen, q1)

        n = random.randint(-20, 20)
        q2 = sa('A5-2', f"Welche Gegenzahl hat {n}?", [str(-n)])
        unique_add(questions, seen, q2)

        n = random.randint(-20, 20)
        dist = abs(n)
        q3 = sa('A5-3', f"Wie weit ist {n} von 0 entfernt?", [str(dist)])
        unique_add(questions, seen, q3)
    return fill_to_count(questions, count)


def gen_a6(count: int) -> List[Dict]:
    questions = []
    seen = set()
    attempts = 0
    max_attempts = count * 20
    while len(questions) < count and attempts < max_attempts:
        attempts += 1
        a = random.randint(-20, 20)
        b = random.randint(-20, 20)
        q1 = sa('A6-1', f"Berechne {a} + {b}.", [str(a + b)])
        unique_add(questions, seen, q1)

        a = random.randint(-20, 20)
        b = random.randint(-20, 20)
        q2 = sa('A6-2', f"Berechne {a} - {b}.", [str(a - b)])
        unique_add(questions, seen, q2)

        a = random.randint(-10, 10)
        b = random.randint(-10, 10)
        q3 = tf('A6-3', f"{a} + {b} ist negativ.", (a + b) < 0)
        unique_add(questions, seen, q3)
    return fill_to_count(questions, count)


def gen_a7(count: int) -> List[Dict]:
    questions = []
    seen = set()
    attempts = 0
    max_attempts = count * 20
    while len(questions) < count and attempts < max_attempts:
        attempts += 1
        whole = random.choice([20, 40, 60, 80, 100])
        num = random.choice([1, 2, 3, 4])
        den = random.choice([2, 4, 5, 10])
        value = whole * num // den
        q1 = sa('A7-1', f"Berechne {num}/{den} von {whole}.", [str(value)])
        unique_add(questions, seen, q1)

        pct = random.choice([10, 20, 25, 50, 75])
        base = random.choice([40, 80, 120, 200])
        value = int(base * pct / 100)
        q2 = sa('A7-2', f"Berechne {pct}% von {base}.", [str(value)])
        unique_add(questions, seen, q2)

        frac = random.choice([(1, 2), (1, 4), (3, 4), (1, 5)])
        pct = int(frac[0] / frac[1] * 100)
        q3 = sa('A7-3', f"Wie viel Prozent sind {frac[0]}/{frac[1]}?", [str(pct), f"{pct}%"])
        unique_add(questions, seen, q3)
    return fill_to_count(questions, count)


def gen_a8(count: int) -> List[Dict]:
    questions = []
    seen = set()
    attempts = 0
    max_attempts = count * 20
    while len(questions) < count and attempts < max_attempts:
        attempts += 1
        frac = random.choice([(1, 2), (1, 4), (3, 4), (1, 5), (3, 5), (1, 8)])
        value = frac[0] / frac[1]
        q1 = sa('A8-1', f"Schreibe {frac[0]}/{frac[1]} als Dezimalzahl.", format_decimal(value))
        unique_add(questions, seen, q1)

        frac = random.choice([(1, 3), (2, 3), (1, 6)])
        q2 = tf('A8-2', f"{frac[0]}/{frac[1]} ergibt eine endliche Dezimalzahl.", False)
        unique_add(questions, seen, q2)

        frac = random.choice([(1, 2), (1, 4), (1, 5), (3, 10)])
        value = frac[0] / frac[1]
        correct = format_decimal(value)[0]
        pool = ["0,2", "0,25", "0,3", "0,4", "0,5", "0,6", "0,75", "0,8"]
        wrong = [p for p in pool if p != correct]
        random.shuffle(wrong)
        q3 = mc('A8-3', f"Welche Dezimalzahl passt zu {frac[0]}/{frac[1]}?", correct, wrong[:3])
        unique_add(questions, seen, q3)
    return fill_to_count(questions, count)


def gen_a9(count: int) -> List[Dict]:
    def answers_simplified(num: int, den: int) -> List[str]:
        simp_num, simp_den = simplify_fraction(num, den)
        return [f"{simp_num}/{simp_den}"]

    dens = [2, 3, 4, 5, 6, 8, 10, 12, 15]
    word_subjects = ['Lena', 'Tom', 'Mia', 'Ali', 'Sara', 'Noah']

    def gen_add(target: int) -> List[Dict]:
        items = []
        seen_local = set()
        attempts = 0
        while len(items) < target and attempts < target * 30:
            attempts += 1
            a = random.randint(1, 5)
            b = random.choice(dens)
            c = random.randint(1, 5)
            d = random.choice(dens)
            num = a * d + c * b
            den = b * d
            if random.random() < 0.35:
                name1, name2 = random.sample(word_subjects, 2)
                qtext = (f"{name1} trinkt {a}/{b} Liter Saft, {name2} trinkt {c}/{d} Liter. "
                         f"Wie viel trinken sie zusammen?")
            else:
                qtext = f"Berechne {a}/{b} + {c}/{d}."
            q = sa('A9-add', qtext, answers_simplified(num, den))
            unique_add(items, seen_local, q)
        return items

    def gen_sub(target: int) -> List[Dict]:
        items = []
        seen_local = set()
        attempts = 0
        while len(items) < target and attempts < target * 40:
            attempts += 1
            a = random.randint(2, 7)
            b = random.choice(dens)
            c = random.randint(1, 5)
            d = random.choice(dens)
            num = a * d - c * b
            den = b * d
            if num <= 0:
                continue
            if random.random() < 0.35:
                name = random.choice(word_subjects)
                qtext = (f"{name} hat {a}/{b} Pizza, isst {c}/{d}. "
                         f"Wie viel bleibt uebrig?")
            else:
                qtext = f"Berechne {a}/{b} - {c}/{d}."
            q = sa('A9-sub', qtext, answers_simplified(num, den))
            unique_add(items, seen_local, q)
        return items

    def gen_mul(target: int) -> List[Dict]:
        items = []
        seen_local = set()
        attempts = 0
        while len(items) < target and attempts < target * 30:
            attempts += 1
            a = random.randint(1, 5)
            b = random.choice(dens)
            c = random.randint(1, 5)
            d = random.choice(dens)
            num = a * c
            den = b * d
            if random.random() < 0.35:
                qtext = (f"Ein Rezept braucht {a}/{b} Liter Milch. "
                         f"Du machst nur {c}/{d} des Rezepts. Wie viel Milch brauchst du?")
            else:
                qtext = f"Berechne {a}/{b} * {c}/{d}."
            q = sa('A9-mul', qtext, answers_simplified(num, den))
            unique_add(items, seen_local, q)
        return items

    per_type = max(1, count // 3)
    remainder = count - (per_type * 3)
    targets = [per_type, per_type, per_type]
    for i in range(remainder):
        targets[i] += 1

    add_items = gen_add(targets[0])
    sub_items = gen_sub(targets[1])
    mul_items = gen_mul(targets[2])
    questions = add_items + sub_items + mul_items
    random.shuffle(questions)
    return questions[:count]


def gen_a10(count: int) -> List[Dict]:
    questions = []
    seen = set()
    attempts = 0
    max_attempts = count * 20
    while len(questions) < count and attempts < max_attempts:
        attempts += 1
        a = random.randint(10, 99) / 10
        b = random.randint(10, 99) / 10
        q1 = sa('A10-1', f"Berechne {format_decimal(a)[0]} + {format_decimal(b)[0]}.", format_decimal(a + b))
        unique_add(questions, seen, q1)

        a = random.randint(10, 99) / 10
        b = random.randint(1, 9) / 10
        q2 = sa('A10-2', f"Berechne {format_decimal(a)[0]} - {format_decimal(b)[0]}.", format_decimal(a - b))
        unique_add(questions, seen, q2)

        a = random.randint(10, 99) / 10
        b = random.choice([0.5, 0.2, 0.1])
        q3 = sa('A10-3', f"Berechne {format_decimal(a)[0]} * {format_decimal(b)[0]}.", format_decimal(a * b))
        unique_add(questions, seen, q3)
    return fill_to_count(questions, count)


def gen_a11(count: int) -> List[Dict]:
    questions = []
    seen = set()
    attempts = 0
    max_attempts = count * 20
    while len(questions) < count and attempts < max_attempts:
        attempts += 1
        a = random.randint(2, 9)
        b = random.randint(2, 9)
        c = random.randint(2, 9)
        q1 = sa('A11-1', f"Berechne {a} + {b} * {c}.", [str(a + b * c)])
        unique_add(questions, seen, q1)

        a = random.randint(2, 9)
        b = random.randint(2, 9)
        c = random.randint(2, 9)
        q2 = sa('A11-2', f"Berechne ({a} + {b}) * {c}.", [str((a + b) * c)])
        unique_add(questions, seen, q2)

        a = random.randint(10, 40)
        b = random.randint(2, 8)
        q3 = sa('A11-3', f"Berechne {a} - {b} * 2.", [str(a - b * 2)])
        unique_add(questions, seen, q3)
    return fill_to_count(questions, count)


def gen_a12(count: int) -> List[Dict]:
    questions = []
    seen = set()
    attempts = 0
    max_attempts = count * 20
    while len(questions) < count and attempts < max_attempts:
        attempts += 1
        x = random.randint(2, 20)
        a = random.randint(2, 10)
        b = x + a
        q1 = sa('A12-1', f"Loese x + {a} = {b}.", [str(x)])
        unique_add(questions, seen, q1)

        x = random.randint(2, 12)
        a = random.randint(2, 6)
        b = a * x
        q2 = sa('A12-2', f"Loese {a}x = {b}.", [str(x)])
        unique_add(questions, seen, q2)

        x = random.randint(1, 9)
        a = random.randint(2, 9)
        b = random.randint(2, 9)
        q3 = sa('A12-3', f"Berechne den Wert von {a}x + {b} fuer x = {x}.", [str(a * x + b)])
        unique_add(questions, seen, q3)
    return fill_to_count(questions, count)


def gen_a13(count: int) -> List[Dict]:
    questions = []
    seen = set()
    attempts = 0
    max_attempts = count * 20
    while len(questions) < count and attempts < max_attempts:
        attempts += 1
        x1 = random.randint(1, 5)
        y1 = x1 * random.choice([2, 3, 4])
        x2 = x1 + 1
        y2 = y1 + (y1 // x1)
        q1 = tf('A13-1', f"Die Wertepaare ({x1}, {y1}) und ({x2}, {y2}) sind proportional.", y1 * x2 == y2 * x1)
        unique_add(questions, seen, q1)

        a = random.randint(1, 5)
        b = a * random.choice([2, 3, 4])
        q2 = sa('A13-2', f"In einer Tabelle gilt: bei {a} sind es {b}. Wie viel ist es bei {a + 2}?", [str(b + 2 * (b // a))])
        unique_add(questions, seen, q2)

        q3 = mc('A13-3', "Welche Achse zeigt meistens die Zeit?", "x-Achse", ["y-Achse", "z-Achse", "keine"])
        unique_add(questions, seen, q3)
    return fill_to_count(questions, count)


def gen_a14(count: int) -> List[Dict]:
    questions = []
    seen = set()
    attempts = 0
    max_attempts = count * 20
    while len(questions) < count and attempts < max_attempts:
        attempts += 1
        a = random.randint(2, 8)
        cost = a * random.choice([2, 3, 4])
        unit = cost / a
        b = a + random.randint(2, 6)
        q1 = sa('A14-1', f"{a} Hefte kosten {cost} Euro. Was kosten {b} Hefte?", format_decimal(unit * b))
        unique_add(questions, seen, q1)

        dist = random.randint(3, 9)
        time = dist * random.choice([4, 5, 6])
        q2 = sa('A14-2', f"Fuer {dist} km brauchst du {time} min. Wie lange fuer 1 km?", [str(time // dist)])
        unique_add(questions, seen, q2)

        a = random.randint(2, 6)
        b = random.randint(3, 8)
        q3 = sa('A14-3', f"Wenn {a} kg {b} Euro kosten, was kosten 1 kg?", format_decimal(b / a))
        unique_add(questions, seen, q3)
    return fill_to_count(questions, count)


def gen_b1(count: int) -> List[Dict]:
    questions = []
    seen = set()
    attempts = 0
    max_attempts = count * 20
    while len(questions) < count and attempts < max_attempts:
        attempts += 1
        q1 = mc('B1-1', "Wie viele Symmetrieachsen hat ein Quadrat?", "4", ["1", "2", "3"])
        unique_add(questions, seen, q1)

        q2 = tf('B1-2', "Ein Rechteck hat zwei Symmetrieachsen.", True)
        unique_add(questions, seen, q2)

        q3 = mc('B1-3', "Welche Figur ist achsensymmetrisch?", "Schmetterling", ["Wolke", "unregelmaessiges Vieleck", "Zickzacklinie"])
        unique_add(questions, seen, q3)
    return fill_to_count(questions, count)


def gen_b2(count: int) -> List[Dict]:
    questions = []
    seen = set()
    attempts = 0
    max_attempts = count * 20
    while len(questions) < count and attempts < max_attempts:
        attempts += 1
        q1 = mc('B2-1', "Welche Figur hat genau drei Seiten?", "Dreieck", ["Viereck", "Fuenfeck", "Kreis"])
        unique_add(questions, seen, q1)

        q2 = mc('B2-2', "Wie nennt man eine Strecke mit Anfangspunkt und ohne Endpunkt?", "Halbgerade", ["Gerade", "Strecke", "Winkel"])
        unique_add(questions, seen, q2)

        q3 = tf('B2-3', "Ein Rechteck hat vier rechte Winkel.", True)
        unique_add(questions, seen, q3)
    return fill_to_count(questions, count)


def gen_b3(count: int) -> List[Dict]:
    questions = []
    seen = set()
    attempts = 0
    max_attempts = count * 20
    while len(questions) < count and attempts < max_attempts:
        attempts += 1
        q1 = sa('B3-1', "Wandle 2 m^2 in cm^2 um.", ["20000"])
        unique_add(questions, seen, q1)

        q2 = sa('B3-2', "Wandle 3 500 cm^2 in m^2 um.", format_decimal(0.35))
        unique_add(questions, seen, q2)

        q3 = mc('B3-3', "Welche Einheit passt zu einer Flaeche?", "cm^2", ["cm", "m", "ml"])
        unique_add(questions, seen, q3)
    return fill_to_count(questions, count)


def gen_b4(count: int) -> List[Dict]:
    questions = []
    seen = set()
    attempts = 0
    max_attempts = count * 20
    while len(questions) < count and attempts < max_attempts:
        attempts += 1
        a = random.randint(3, 9)
        b = random.randint(3, 9)
        q1 = sa('B4-1', f"Berechne den Umfang eines Rechtecks mit a={a} cm und b={b} cm.", [str(2 * (a + b))])
        unique_add(questions, seen, q1)

        q2 = sa('B4-2', f"Berechne den Flaecheninhalt eines Rechtecks mit a={a} cm und b={b} cm.", [str(a * b)])
        unique_add(questions, seen, q2)

        q3 = tf('B4-3', "Umfang und Flaeche haben unterschiedliche Einheiten.", True)
        unique_add(questions, seen, q3)
    return fill_to_count(questions, count)


def gen_b5(count: int) -> List[Dict]:
    questions = []
    seen = set()
    attempts = 0
    max_attempts = count * 20
    while len(questions) < count and attempts < max_attempts:
        attempts += 1
        q1 = mc('B5-1', "Wie viele Kanten hat ein Wuerfel?", "12", ["6", "8", "10"])
        unique_add(questions, seen, q1)

        q2 = mc('B5-2', "Wie viele Flaechen hat ein Quader?", "6", ["4", "5", "8"])
        unique_add(questions, seen, q2)

        q3 = tf('B5-3', "Ein Zylinder hat zwei Kreisflaechen.", True)
        unique_add(questions, seen, q3)
    return fill_to_count(questions, count)


def gen_b6(count: int) -> List[Dict]:
    questions = []
    seen = set()
    attempts = 0
    max_attempts = count * 20
    while len(questions) < count and attempts < max_attempts:
        attempts += 1
        a = random.randint(2, 8)
        b = random.randint(2, 8)
        c = random.randint(2, 8)
        q1 = sa('B6-1', f"Berechne das Volumen eines Quaders mit {a} cm, {b} cm, {c} cm.", [str(a * b * c)])
        unique_add(questions, seen, q1)

        liters = random.randint(1, 9)
        q2 = sa('B6-2', f"Wandle {liters} dm^3 in Liter um.", [str(liters)])
        unique_add(questions, seen, q2)

        q3 = mc('B6-3', "Welche Einheit passt zum Volumen?", "cm^3", ["cm", "cm^2", "kg"])
        unique_add(questions, seen, q3)
    return fill_to_count(questions, count)


def gen_b7(count: int) -> List[Dict]:
    questions = []
    seen = set()
    attempts = 0
    max_attempts = count * 20
    while len(questions) < count and attempts < max_attempts:
        attempts += 1
        angle = random.choice([30, 45, 60, 90, 120, 150])
        kind = 'spitz'
        if angle == 90:
            kind = 'recht'
        elif angle > 90:
            kind = 'stumpf'
        q1 = mc('B7-1', f"Ein Winkel mit {angle} Grad ist ...", kind, ["spitz" if kind != "spitz" else "stumpf", "recht", "gestreckt"])
        unique_add(questions, seen, q1)

        q2 = sa('B7-2', "Wie gross ist ein rechter Winkel?", ["90", "90 Grad"])
        unique_add(questions, seen, q2)

        q3 = tf('B7-3', "Ein spitzer Winkel ist kleiner als 90 Grad.", True)
        unique_add(questions, seen, q3)
    return fill_to_count(questions, count)


def gen_b8(count: int) -> List[Dict]:
    questions = []
    seen = set()
    attempts = 0
    max_attempts = count * 20
    while len(questions) < count and attempts < max_attempts:
        attempts += 1
        a = random.randint(30, 80)
        b = random.randint(30, 80)
        c = 180 - a - b
        if c <= 0:
            continue
        q1 = sa('B8-1', f"In einem Dreieck sind zwei Winkel {a} Grad und {b} Grad. Wie gross ist der dritte Winkel?", [str(c)])
        unique_add(questions, seen, q1)

        q2 = sa('B8-2', "Wie gross ist die Winkelsumme im Viereck?", ["360"])
        unique_add(questions, seen, q2)

        q3 = tf('B8-3', "Ein gleichseitiges Dreieck hat drei gleiche Winkel.", True)
        unique_add(questions, seen, q3)
    return fill_to_count(questions, count)


def gen_b9(count: int) -> List[Dict]:
    questions = []
    seen = set()
    attempts = 0
    max_attempts = count * 20
    while len(questions) < count and attempts < max_attempts:
        attempts += 1
        r = random.randint(2, 10)
        u = 2 * 3.14 * r
        q1 = sa('B9-1', f"Berechne den Umfang eines Kreises mit r={r} cm (pi=3,14).", format_decimal(u))
        unique_add(questions, seen, q1)

        r = random.randint(2, 6)
        a = 3.14 * r * r
        q2 = sa('B9-2', f"Berechne die Flaeche eines Kreises mit r={r} cm (pi=3,14).", format_decimal(a))
        unique_add(questions, seen, q2)

        q3 = mc('B9-3', "Wie haengen Durchmesser d und Radius r zusammen?", "d = 2r", ["d = r/2", "d = r", "d = r^2"])
        unique_add(questions, seen, q3)
    return fill_to_count(questions, count)


def gen_b10(count: int) -> List[Dict]:
    questions = []
    seen = set()
    attempts = 0
    max_attempts = count * 20
    while len(questions) < count and attempts < max_attempts:
        attempts += 1
        scale = random.choice([50, 100, 200, 500, 1000, 50000])
        cm = random.randint(2, 9)
        real_cm = cm * scale
        text = f"Ein Plan hat den Massstab 1:{scale}. {cm} cm im Plan entsprechen wie vielen cm in echt?"
        q1 = sa('B10-1', text, [str(real_cm)])
        unique_add(questions, seen, q1)

        scale = random.choice([20, 50, 100])
        real_cm = scale * random.randint(2, 9)
        cm = real_cm // scale
        q2 = sa('B10-2', f"Massstab 1:{scale}. Wie lang ist eine reale Strecke von {real_cm} cm im Plan?", [str(cm)])
        unique_add(questions, seen, q2)

        q3 = tf('B10-3', "Massstab 1:100 bedeutet 1 cm im Plan sind 100 cm in echt.", True)
        unique_add(questions, seen, q3)
    return fill_to_count(questions, count)


def generate_for_module(code: str, count: int) -> List[Dict]:
    generators = {
        'A1': gen_a1,
        'A2': gen_a2,
        'A3': gen_a3,
        'A4': gen_a4,
        'A5': gen_a5,
        'A6': gen_a6,
        'A7': gen_a7,
        'A8': gen_a8,
        'A9': gen_a9,
        'A10': gen_a10,
        'A11': gen_a11,
        'A12': gen_a12,
        'A13': gen_a13,
        'A14': gen_a14,
        'B1': gen_b1,
        'B2': gen_b2,
        'B3': gen_b3,
        'B4': gen_b4,
        'B5': gen_b5,
        'B6': gen_b6,
        'B7': gen_b7,
        'B8': gen_b8,
        'B9': gen_b9,
        'B10': gen_b10,
    }
    if code not in generators:
        raise ValueError(f"Unknown module code: {code}")
    return generators[code](count)


def update_manifest_and_generate(count: int, seed: int) -> None:
    random.seed(seed)
    os.makedirs(QUIZ_DIR, exist_ok=True)

    with open(MANIFEST_PATH, 'r', encoding='ascii') as f:
        manifest = json.load(f)

    quizzes = []
    for num, code, title in MODULES:
        quiz_slug = f"quiz-{num:02d}"
        quiz_name = f"Quiz Lektion {num:02d}: {code} {title}"
        quiz_path = os.path.join(QUIZ_DIR, quiz_slug)
        os.makedirs(quiz_path, exist_ok=True)

        intro_path = os.path.join(quiz_path, 'intro.md')
        questions_path = os.path.join(quiz_path, 'questions.json')

        intro = (
            f"# {quiz_name}\n\n"
            "Bearbeite die Aufgaben ohne Hilfsmittel, wenn moeglich.\n"
            "Nach dem Quiz pruefst du jede falsche Antwort und notierst den Rechenweg.\n"
        )
        with open(intro_path, 'w', encoding='ascii') as f:
            f.write(intro)

        questions = generate_for_module(code, count)
        with open(questions_path, 'w', encoding='ascii') as f:
            json.dump({'questions': questions}, f, indent=2)
            f.write('\n')

        quizzes.append({
            'slug': quiz_slug,
            'name': quiz_name,
            'introfile': f"/content/courses/mathe6/quizzes/{quiz_slug}/intro.md",
            'questionsfile': f"/content/courses/mathe6/quizzes/{quiz_slug}/questions.json",
            'grade': 10,
        })

    sections = manifest.get('sections', [])
    for idx, section in enumerate(sections):
        num = section.get('number', idx + 1)
        quiz_slug = f"quiz-{num:02d}"
        activities = section.get('activities', [])
        if not any(a.get('type') == 'quiz' and a.get('quiz') == quiz_slug for a in activities):
            activities.append({'type': 'quiz', 'quiz': quiz_slug})
        section['activities'] = activities

    manifest['quizzes'] = quizzes

    with open(MANIFEST_PATH, 'w', encoding='ascii') as f:
        json.dump(manifest, f, indent=2)
        f.write('\n')


def main() -> None:
    parser = argparse.ArgumentParser(description='Generate Mathe 6 quizzes + update manifest.')
    parser.add_argument('--count', type=int, default=24, help='Questions per quiz')
    parser.add_argument('--seed', type=int, default=42, help='Random seed')
    args = parser.parse_args()
    update_manifest_and_generate(args.count, args.seed)


if __name__ == '__main__':
    main()
