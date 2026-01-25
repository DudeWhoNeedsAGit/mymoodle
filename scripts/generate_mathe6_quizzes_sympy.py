#!/usr/bin/env python3
import argparse
import json
import os
import random
import sys
from typing import List, Dict

try:
    from sympy import Rational
except ImportError:
    print("Missing dependency: sympy. Install with: pip install sympy", file=sys.stderr)
    raise

BASE_DIR = os.path.abspath(os.path.join(os.path.dirname(__file__), '..'))
COURSE_DIR = os.path.join(BASE_DIR, 'content', 'courses', 'mathe6')
MANIFEST_PATH = os.path.join(COURSE_DIR, 'manifest.json')
QUIZ_DIR = os.path.join(COURSE_DIR, 'quizzes')

SCRIPT_DIR = os.path.dirname(__file__)
sys.path.insert(0, SCRIPT_DIR)
import generate_mathe6_quizzes as legacy  # noqa: E402

MODULES = legacy.MODULES
SYMPY_MODULES = {
    'A1', 'A2', 'A3', 'A4', 'A5', 'A6', 'A7', 'A8', 'A9', 'A10', 'A11', 'A12', 'A13', 'A14',
    'B1', 'B2', 'B3', 'B4',
}
EXCLUDED_MODULES = {'B5', 'B6', 'B7', 'B8', 'B9', 'B10'}
DIFFICULTIES = ('easy', 'normal', 'hard')


def parse_mix(raw: str) -> Dict[str, int]:
    if not raw:
        return {}
    parts = [p.strip() for p in raw.split(',') if p.strip()]
    if len(parts) != 3:
        raise ValueError("mix must be three comma-separated percentages, e.g. 20,50,30")
    values = [int(p) for p in parts]
    if any(v < 0 for v in values):
        raise ValueError("mix percentages must be >= 0")
    if sum(values) == 0:
        raise ValueError("mix percentages must sum to > 0")
    return {'easy': values[0], 'normal': values[1], 'hard': values[2]}


def allocate_counts(total: int, mix: Dict[str, int]) -> Dict[str, int]:
    if not mix:
        return {'normal': total}
    weights = [mix.get(k, 0) for k in DIFFICULTIES]
    total_weight = sum(weights)
    raw = [total * w / total_weight for w in weights]
    counts = [int(r) for r in raw]
    remainder = total - sum(counts)
    order = sorted(range(3), key=lambda i: (raw[i] - counts[i]), reverse=True)
    for i in range(remainder):
        counts[order[i % 3]] += 1
    return {DIFFICULTIES[i]: counts[i] for i in range(3) if counts[i] > 0}


def scale_bounds(lo: int, hi: int, difficulty: str) -> Dict[str, int]:
    span = hi - lo
    if difficulty == 'easy':
        new_lo = lo
        new_hi = lo + max(1, int(span * 0.6))
    elif difficulty == 'hard':
        extra = max(1, int(span * 0.3))
        new_lo = lo - extra
        new_hi = hi + extra
    else:
        new_lo, new_hi = lo, hi
    if lo >= 1:
        new_lo = max(1, new_lo)
    return {'lo': new_lo, 'hi': new_hi}


def rint(lo: int, hi: int, difficulty: str) -> int:
    bounds = scale_bounds(lo, hi, difficulty)
    return random.randint(bounds['lo'], bounds['hi'])


def tag_questions(questions: List[Dict], difficulty: str) -> List[Dict]:
    for q in questions:
        q['difficulty'] = difficulty
    return questions


def sa(name: str, text: str, answers: List[str]) -> Dict:
    return {
        'type': 'shortanswer',
        'name': name,
        'text': text,
        'answers': [{'text': a} for a in answers],
    }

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


def format_decimal(value: float) -> List[str]:
    return legacy.format_decimal(value)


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


def fraction_str(value: Rational) -> str:
    return f"{value.p}/{value.q}"


def gen_a1(count: int, seed: int, difficulty: str) -> List[Dict]:
    random.seed(seed)
    questions = []
    seen = set()
    attempts = 0
    while len(questions) < count and attempts < count * 20:
        attempts += 1
        a = rint(10_000, 900_000, difficulty)
        b = rint(10_000, 900_000, difficulty)
        if a == b:
            continue
        bigger = max(a, b)
        q1 = mc('A1-1', f"Welche Zahl ist groesser: {a} oder {b}?", str(bigger), [str(a + 1), str(a - 1), str(bigger + 10)])
        unique_add(questions, seen, q1)

        n = rint(10_000, 999_999, difficulty)
        rounded = int(round(n, -3))
        q2 = sa('A1-2', f"Runde {n} auf Tausender.", [f"{rounded}"])
        unique_add(questions, seen, q2)

        n = rint(10_000, 999_999, difficulty)
        digit_pos = random.choice(['Zehner', 'Hunderter', 'Tausender'])
        pos_map = {'Zehner': 1, 'Hunderter': 2, 'Tausender': 3}
        digit = (n // (10 ** pos_map[digit_pos])) % 10
        q3 = sa('A1-3', f"Welche Ziffer steht an der {digit_pos}-Stelle von {n}?", [str(digit)])
        unique_add(questions, seen, q3)
    return fill_to_count(questions, count)


def gen_a2(count: int, seed: int, difficulty: str) -> List[Dict]:
    random.seed(seed)
    questions = []
    seen = set()
    attempts = 0
    while len(questions) < count and attempts < count * 20:
        attempts += 1
        a = rint(100, 900, difficulty)
        b = rint(100, 900, difficulty)
        q1 = sa('A2-1', f"Berechne {a} + {b}.", [str(a + b)])
        unique_add(questions, seen, q1)

        a = rint(200, 999, difficulty)
        b = rint(10, 199, difficulty)
        q2 = sa('A2-2', f"Berechne {a} - {b}.", [str(a - b)])
        unique_add(questions, seen, q2)

        a = rint(20, 200, difficulty)
        b = rint(2, 9, difficulty)
        correct = a * b
        wrong = [str(correct + b), str(correct - a), str(correct + 10)]
        q3 = mc('A2-3', f"Berechne {a} * {b}.", str(correct), wrong)
        unique_add(questions, seen, q3)
    return fill_to_count(questions, count)


def gen_a3(count: int, seed: int, difficulty: str) -> List[Dict]:
    random.seed(seed)
    questions = []
    seen = set()
    attempts = 0
    while len(questions) < count and attempts < count * 20:
        attempts += 1
        a = rint(200, 900, difficulty)
        b = rint(20, 90, difficulty)
        q1 = sa('A3-1', f"Berechne {a} * {b}.", [str(a * b)])
        unique_add(questions, seen, q1)

        b = rint(2, 9, difficulty)
        q = rint(50, 200, difficulty)
        a = b * q
        q2 = sa('A3-2', f"Berechne {a} : {b}.", [str(q)])
        unique_add(questions, seen, q2)

        a = rint(1_000, 9_000, difficulty)
        b = random.choice([10, 100, 1000])
        q3 = sa('A3-3', f"Berechne {a} : {b}.", format_decimal(a / b))
        unique_add(questions, seen, q3)
    return fill_to_count(questions, count)


def gen_a4(count: int, seed: int, difficulty: str) -> List[Dict]:
    random.seed(seed)
    questions = []
    seen = set()
    attempts = 0
    while len(questions) < count and attempts < count * 20:
        attempts += 1
        km = rint(1, 9, difficulty)
        meters = km * 1000
        q1 = sa('A4-1', f"Wandle {km} km in Meter um.", [str(meters)])
        unique_add(questions, seen, q1)

        grams = rint(200, 9000, difficulty)
        kg = grams / 1000
        q2 = sa('A4-2', f"Wandle {grams} g in kg um.", format_decimal(kg))
        unique_add(questions, seen, q2)

        hours = rint(1, 3, difficulty)
        minutes = rint(10, 50, difficulty)
        total = hours * 60 + minutes
        q3 = sa('A4-3', f"Wie viele Minuten sind {hours} h {minutes} min?", [str(total)])
        unique_add(questions, seen, q3)
    return fill_to_count(questions, count)


def gen_a5(count: int, seed: int, difficulty: str) -> List[Dict]:
    random.seed(seed)
    questions = []
    seen = set()
    attempts = 0
    while len(questions) < count and attempts < count * 20:
        attempts += 1
        a = rint(-20, 20, difficulty)
        b = rint(-20, 20, difficulty)
        if a == b:
            continue
        correct = a if a > b else b
        q1 = mc('A5-1', f"Welche Zahl ist groesser: {a} oder {b}?", str(correct), [str(correct - 1), str(correct + 2), str(-correct)])
        unique_add(questions, seen, q1)

        n = rint(-20, 20, difficulty)
        q2 = sa('A5-2', f"Welche Gegenzahl hat {n}?", [str(-n)])
        unique_add(questions, seen, q2)

        n = rint(-20, 20, difficulty)
        dist = abs(n)
        q3 = sa('A5-3', f"Wie weit ist {n} von 0 entfernt?", [str(dist)])
        unique_add(questions, seen, q3)
    return fill_to_count(questions, count)


def gen_a6(count: int, seed: int, difficulty: str) -> List[Dict]:
    random.seed(seed)
    questions = []
    seen = set()
    attempts = 0
    while len(questions) < count and attempts < count * 20:
        attempts += 1
        a = rint(-20, 20, difficulty)
        b = rint(-20, 20, difficulty)
        q1 = sa('A6-1', f"Berechne {a} + {b}.", [str(a + b)])
        unique_add(questions, seen, q1)

        a = rint(-20, 20, difficulty)
        b = rint(-20, 20, difficulty)
        q2 = sa('A6-2', f"Berechne {a} - {b}.", [str(a - b)])
        unique_add(questions, seen, q2)

        a = rint(-10, 10, difficulty)
        b = rint(-10, 10, difficulty)
        q3 = tf('A6-3', f"{a} + {b} ist negativ.", (a + b) < 0)
        unique_add(questions, seen, q3)
    return fill_to_count(questions, count)


def gen_a7(count: int, seed: int, difficulty: str) -> List[Dict]:
    random.seed(seed)
    questions = []
    seen = set()
    attempts = 0
    while len(questions) < count and attempts < count * 20:
        attempts += 1
        whole_pool = [20, 40, 60, 80, 100]
        if difficulty == 'hard':
            whole_pool += [120, 150, 200]
        whole = random.choice(whole_pool)
        num = random.choice([1, 2, 3, 4])
        den = random.choice([2, 4, 5, 10])
        value = int(Rational(num, den) * whole)
        q1 = sa('A7-1', f"Berechne {num}/{den} von {whole}.", [str(value)])
        unique_add(questions, seen, q1)

        pct_pool = [10, 20, 25, 50, 75]
        if difficulty == 'hard':
            pct_pool += [12, 15, 30, 60]
        pct = random.choice(pct_pool)
        base_pool = [40, 80, 120, 200]
        if difficulty == 'hard':
            base_pool += [240, 300, 400]
        base = random.choice(base_pool)
        value = int(Rational(pct, 100) * base)
        q2 = sa('A7-2', f"Berechne {pct}% von {base}.", [str(value)])
        unique_add(questions, seen, q2)

        frac = random.choice([(1, 2), (1, 4), (3, 4), (1, 5), (2, 5)] if difficulty == 'hard' else [(1, 2), (1, 4), (3, 4), (1, 5)])
        pct = int(Rational(frac[0], frac[1]) * 100)
        q3 = sa('A7-3', f"Wie viel Prozent sind {frac[0]}/{frac[1]}?", [str(pct), f"{pct}%"])
        unique_add(questions, seen, q3)
    return fill_to_count(questions, count)


def gen_a8(count: int, seed: int, difficulty: str) -> List[Dict]:
    random.seed(seed)
    questions = []
    seen = set()
    attempts = 0
    while len(questions) < count and attempts < count * 20:
        attempts += 1
        frac_pool = [(1, 2), (1, 4), (3, 4), (1, 5), (3, 5), (1, 8)]
        if difficulty == 'hard':
            frac_pool += [(5, 8), (7, 8)]
        frac = random.choice(frac_pool)
        value = Rational(frac[0], frac[1])
        q1 = sa('A8-1', f"Schreibe {frac[0]}/{frac[1]} als Dezimalzahl.", format_decimal(float(value)))
        unique_add(questions, seen, q1)

        frac = random.choice([(1, 3), (2, 3), (1, 6)] if difficulty == 'normal' else [(1, 3), (2, 3), (1, 6), (5, 6)])
        q2 = tf('A8-2', f"{frac[0]}/{frac[1]} ergibt eine endliche Dezimalzahl.", False)
        unique_add(questions, seen, q2)

        frac = random.choice([(1, 2), (1, 4), (1, 5), (3, 10)] if difficulty == 'normal' else [(1, 2), (1, 4), (1, 5), (3, 10), (7, 10)])
        value = Rational(frac[0], frac[1])
        correct = format_decimal(float(value))[0]
        pool = ["0,2", "0,25", "0,3", "0,4", "0,5", "0,6", "0,75", "0,8"]
        wrong = [p for p in pool if p != correct]
        random.shuffle(wrong)
        q3 = mc('A8-3', f"Welche Dezimalzahl passt zu {frac[0]}/{frac[1]}?", correct, wrong[:3])
        unique_add(questions, seen, q3)
    return fill_to_count(questions, count)



def build_a9_questions(count: int, seed: int, difficulty: str) -> List[Dict]:
    random.seed(seed)
    dens = [2, 3, 4, 5, 6, 8, 10, 12, 15]
    if difficulty == 'hard':
        dens += [16, 18, 20]
    names = ['Lena', 'Tom', 'Mia', 'Ali', 'Sara', 'Noah']

    per_type = max(1, count // 3)
    remainder = count - (per_type * 3)
    targets = [per_type, per_type, per_type]
    for i in range(remainder):
        targets[i] += 1

    questions: List[Dict] = []

    def add_question(q):
        questions.append(q)

    for _ in range(targets[0]):
        a, b = rint(1, 5, difficulty), random.choice(dens)
        c, d = rint(1, 5, difficulty), random.choice(dens)
        result = Rational(a, b) + Rational(c, d)
        if random.random() < 0.35:
            name1, name2 = random.sample(names, 2)
            text = (f"{name1} trinkt {a}/{b} Liter Saft, {name2} trinkt {c}/{d} Liter. "
                    f"Wie viel trinken sie zusammen?")
        else:
            text = f"Berechne {a}/{b} + {c}/{d}."
        add_question(sa('A9-add', text, [fraction_str(result)]))

    for _ in range(targets[1]):
        a, b = rint(2, 7, difficulty), random.choice(dens)
        c, d = rint(1, 5, difficulty), random.choice(dens)
        result = Rational(a, b) - Rational(c, d)
        if result <= 0:
            result = -result
            a, b, c, d = c, d, a, b
        if random.random() < 0.35:
            name = random.choice(names)
            text = (f"{name} hat {a}/{b} Pizza, isst {c}/{d}. "
                    f"Wie viel bleibt uebrig?")
        else:
            text = f"Berechne {a}/{b} - {c}/{d}."
        add_question(sa('A9-sub', text, [fraction_str(result)]))

    for _ in range(targets[2]):
        a, b = rint(1, 5, difficulty), random.choice(dens)
        c, d = rint(1, 5, difficulty), random.choice(dens)
        result = Rational(a, b) * Rational(c, d)
        if random.random() < 0.35:
            text = (f"Ein Rezept braucht {a}/{b} Liter Milch. "
                    f"Du machst nur {c}/{d} des Rezepts. Wie viel Milch brauchst du?")
        else:
            text = f"Berechne {a}/{b} * {c}/{d}."
        add_question(sa('A9-mul', text, [fraction_str(result)]))

    random.shuffle(questions)
    return questions[:count]


def gen_a10(count: int, seed: int, difficulty: str) -> List[Dict]:
    random.seed(seed)
    questions = []
    seen = set()
    attempts = 0
    while len(questions) < count and attempts < count * 20:
        attempts += 1
        a = Rational(rint(10, 99, difficulty), 10)
        b = Rational(rint(10, 99, difficulty), 10)
        q1 = sa('A10-1', f"Berechne {format_decimal(float(a))[0]} + {format_decimal(float(b))[0]}.", format_decimal(float(a + b)))
        unique_add(questions, seen, q1)

        a = Rational(rint(10, 99, difficulty), 10)
        b = Rational(rint(1, 9, difficulty), 10)
        q2 = sa('A10-2', f"Berechne {format_decimal(float(a))[0]} - {format_decimal(float(b))[0]}.", format_decimal(float(a - b)))
        unique_add(questions, seen, q2)

        a = Rational(rint(10, 99, difficulty), 10)
        b = random.choice([Rational(1, 2), Rational(1, 5), Rational(1, 10)])
        q3 = sa('A10-3', f"Berechne {format_decimal(float(a))[0]} * {format_decimal(float(b))[0]}.", format_decimal(float(a * b)))
        unique_add(questions, seen, q3)
    return fill_to_count(questions, count)


def gen_a11(count: int, seed: int, difficulty: str) -> List[Dict]:
    random.seed(seed)
    questions = []
    seen = set()
    attempts = 0
    while len(questions) < count and attempts < count * 20:
        attempts += 1
        a = rint(2, 9, difficulty)
        b = rint(2, 9, difficulty)
        c = rint(2, 9, difficulty)
        q1 = sa('A11-1', f"Berechne {a} + {b} * {c}.", [str(a + b * c)])
        unique_add(questions, seen, q1)

        a = rint(2, 9, difficulty)
        b = rint(2, 9, difficulty)
        c = rint(2, 9, difficulty)
        q2 = sa('A11-2', f"Berechne ({a} + {b}) * {c}.", [str((a + b) * c)])
        unique_add(questions, seen, q2)

        a = rint(10, 40, difficulty)
        b = rint(2, 8, difficulty)
        q3 = sa('A11-3', f"Berechne {a} - {b} * 2.", [str(a - b * 2)])
        unique_add(questions, seen, q3)
    return fill_to_count(questions, count)


def gen_a12(count: int, seed: int, difficulty: str) -> List[Dict]:
    random.seed(seed)
    questions = []
    seen = set()
    attempts = 0
    while len(questions) < count and attempts < count * 20:
        attempts += 1
        x = rint(2, 20, difficulty)
        a = rint(2, 10, difficulty)
        b = x + a
        q1 = sa('A12-1', f"Loese x + {a} = {b}.", [str(x)])
        unique_add(questions, seen, q1)

        x = rint(2, 12, difficulty)
        a = rint(2, 6, difficulty)
        b = a * x
        q2 = sa('A12-2', f"Loese {a}x = {b}.", [str(x)])
        unique_add(questions, seen, q2)

        x = rint(1, 9, difficulty)
        a = rint(2, 9, difficulty)
        b = rint(2, 9, difficulty)
        q3 = sa('A12-3', f"Berechne den Wert von {a}x + {b} fuer x = {x}.", [str(a * x + b)])
        unique_add(questions, seen, q3)
    return fill_to_count(questions, count)


def gen_a13(count: int, seed: int, difficulty: str) -> List[Dict]:
    random.seed(seed)
    questions = []
    seen = set()
    attempts = 0
    while len(questions) < count and attempts < count * 20:
        attempts += 1
        x1 = rint(1, 5, difficulty)
        y1 = x1 * random.choice([2, 3, 4])
        x2 = x1 + 1
        y2 = y1 + (y1 // x1)
        q1 = tf('A13-1', f"Die Wertepaare ({x1}, {y1}) und ({x2}, {y2}) sind proportional.", y1 * x2 == y2 * x1)
        unique_add(questions, seen, q1)

        a = rint(1, 5, difficulty)
        b = a * random.choice([2, 3, 4])
        q2 = sa('A13-2', f"In einer Tabelle gilt: bei {a} sind es {b}. Wie viel ist es bei {a + 2}?", [str(b + 2 * (b // a))])
        unique_add(questions, seen, q2)

        q3 = mc('A13-3', "Welche Achse zeigt meistens die Zeit?", "x-Achse", ["y-Achse", "z-Achse", "keine"])
        unique_add(questions, seen, q3)
    return fill_to_count(questions, count)


def gen_a14(count: int, seed: int, difficulty: str) -> List[Dict]:
    random.seed(seed)
    questions = []
    seen = set()
    attempts = 0
    while len(questions) < count and attempts < count * 20:
        attempts += 1
        a = rint(2, 8, difficulty)
        cost = a * random.choice([2, 3, 4])
        unit = Rational(cost, a)
        b = a + rint(2, 6, difficulty)
        q1 = sa('A14-1', f"{a} Hefte kosten {cost} Euro. Was kosten {b} Hefte?", format_decimal(float(unit * b)))
        unique_add(questions, seen, q1)

        dist = rint(3, 9, difficulty)
        time = dist * random.choice([4, 5, 6])
        q2 = sa('A14-2', f"Fuer {dist} km brauchst du {time} min. Wie lange fuer 1 km?", [str(time // dist)])
        unique_add(questions, seen, q2)

        a = rint(2, 6, difficulty)
        b = rint(3, 8, difficulty)
        q3 = sa('A14-3', f"Wenn {a} kg {b} Euro kosten, was kosten 1 kg?", format_decimal(float(Rational(b, a))))
        unique_add(questions, seen, q3)
    return fill_to_count(questions, count)


def gen_b1(count: int, seed: int, difficulty: str) -> List[Dict]:
    random.seed(seed)
    questions = []
    seen = set()
    attempts = 0
    while len(questions) < count and attempts < count * 20:
        attempts += 1
        q1 = mc('B1-1', "Wie viele Symmetrieachsen hat ein Quadrat?", "4", ["1", "2", "3"])
        unique_add(questions, seen, q1)

        q2 = tf('B1-2', "Ein Rechteck hat zwei Symmetrieachsen.", True)
        unique_add(questions, seen, q2)

        q3 = mc('B1-3', "Welche Figur ist achsensymmetrisch?", "Schmetterling", ["Wolke", "unregelmaessiges Vieleck", "Zickzacklinie"])
        unique_add(questions, seen, q3)
    return fill_to_count(questions, count)


def gen_b2(count: int, seed: int, difficulty: str) -> List[Dict]:
    random.seed(seed)
    questions = []
    seen = set()
    attempts = 0
    while len(questions) < count and attempts < count * 20:
        attempts += 1
        q1 = mc('B2-1', "Welche Figur hat genau drei Seiten?", "Dreieck", ["Viereck", "Fuenfeck", "Kreis"])
        unique_add(questions, seen, q1)

        q2 = mc('B2-2', "Wie nennt man eine Strecke mit Anfangspunkt und ohne Endpunkt?", "Halbgerade", ["Gerade", "Strecke", "Winkel"])
        unique_add(questions, seen, q2)

        q3 = tf('B2-3', "Ein Rechteck hat vier rechte Winkel.", True)
        unique_add(questions, seen, q3)
    return fill_to_count(questions, count)


def gen_b3(count: int, seed: int, difficulty: str) -> List[Dict]:
    random.seed(seed)
    questions = []
    seen = set()
    attempts = 0
    while len(questions) < count and attempts < count * 20:
        attempts += 1
        q1 = sa('B3-1', "Wandle 2 m^2 in cm^2 um.", ["20000"])
        unique_add(questions, seen, q1)

        q2 = sa('B3-2', "Wandle 3 500 cm^2 in m^2 um.", format_decimal(0.35))
        unique_add(questions, seen, q2)

        q3 = mc('B3-3', "Welche Einheit passt zu einer Flaeche?", "cm^2", ["cm", "m", "ml"])
        unique_add(questions, seen, q3)
    return fill_to_count(questions, count)


def gen_b4(count: int, seed: int, difficulty: str) -> List[Dict]:
    random.seed(seed)
    questions = []
    seen = set()
    attempts = 0
    while len(questions) < count and attempts < count * 20:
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


def generate_for_module(code: str, count: int, seed: int, mix: Dict[str, int]) -> List[Dict]:
    if code in EXCLUDED_MODULES:
        return legacy.generate_for_module(code, count)
    generators = {
        'A1': gen_a1,
        'A2': gen_a2,
        'A3': gen_a3,
        'A4': gen_a4,
        'A5': gen_a5,
        'A6': gen_a6,
        'A7': gen_a7,
        'A8': gen_a8,
        'A9': build_a9_questions,
        'A10': gen_a10,
        'A11': gen_a11,
        'A12': gen_a12,
        'A13': gen_a13,
        'A14': gen_a14,
        'B1': gen_b1,
        'B2': gen_b2,
        'B3': gen_b3,
        'B4': gen_b4,
    }
    if code in generators:
        allocations = allocate_counts(count, mix)
        questions: List[Dict] = []
        for idx, (difficulty, portion) in enumerate(allocations.items()):
            batch = generators[code](portion, seed + (idx + 1) * 1000, difficulty)
            questions.extend(tag_questions(batch, difficulty))
        random.shuffle(questions)
        return questions[:count]
    print(f"[sympy] Fallback to legacy for {code}", file=sys.stderr)
    return legacy.generate_for_module(code, count)


def update_manifest_and_generate(count: int, seed: int, mix: Dict[str, int]) -> None:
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

        questions = generate_for_module(code, count, seed, mix)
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


def main() -> int:
    parser = argparse.ArgumentParser(description="Generate Mathe6 quizzes using SymPy (A9) + legacy generators.")
    parser.add_argument('--count', type=int, default=24)
    parser.add_argument('--seed', type=int, default=42)
    parser.add_argument('--mix', type=str, default=None)
    args = parser.parse_args()
    mix = parse_mix(args.mix) if args.mix else {}
    update_manifest_and_generate(args.count, args.seed, mix)
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
