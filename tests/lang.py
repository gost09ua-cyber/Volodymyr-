#!/usr/bin/env python3
"""Перевірка перекладів: кожен український текст у коді має бути у src/lang/uk.luau,
а в кожній мові — та сама кількість рядків і ті самі {1}, {2}, {name}."""
import re, glob, os, sys
os.chdir(os.path.join(os.path.dirname(__file__), ".."))
def lines(p):
    return [l for l in re.search(r"\[==\[\n(.*?)\]==\]", open(p, encoding="utf8").read(), re.S).group(1).split("\n") if l]
uk = lines("src/lang/uk.luau")
essential = uk.index("Газ") + 1  # далі йде сюжет: якщо його немає, показуємо англійською
story = uk.index("ТИХА ГАВАНЬ") + 1  # а після сюжету — імена пацієнтів
uk_nl = [l.replace("\\n", "\n") for l in uk]
bad = 0
def fail(*a):
    global bad
    bad += 1
    print("ПОМИЛКА", *a)
if len(set(uk)) != len(uk): fail("дублікати", [l for l in uk if uk.count(l) > 1])
codes = re.findall(r'\{ "([a-z-]+)", "', open("src/shared/Lang.luau", encoding="utf8").read())
for c in codes:
    p = f"src/lang/{c}.luau"
    if not os.path.exists(p): fail("немає файлу", p); continue
    L = lines(p)
    if len(L) not in (essential, story, len(uk)): fail(c, "рядків", len(L), "замість", essential, "або", len(uk))
    for a, b in zip(uk, L):
        if sorted(re.findall(r"\{\w+\}", a)) != sorted(re.findall(r"\{\w+\}", b)): fail(c, a, "<>", b)
        if c != "uk" and re.search(r"[іїєґІЇЄҐ]", b) and c != "kk": fail(c, "лишилась українська:", b)
exact = set(uk_nl)
pats = [re.compile("^" + re.sub(r"\\\{\d\\\}", ".*?", re.escape(l)) + "$", re.S) for l in uk if re.search(r"\{\d\}", l)]
def ok(t):
    t = t.strip().strip("·").strip()
    if t + " X1" != t and any(p.match(t + " X1") for p in pats): return True
    if not re.search("[А-Яа-яіїєґІЇЄҐ]", t) or t in exact: return True
    for sep in ("\n", "   ", " · ", " → "):
        if sep in t: return all(ok(p) for p in t.split(sep))
    m = re.match(r"^(?:•\s|\[.*?\]\s|[\w ]+ — )(.+)$", t)
    if m and ok(m.group(1)): return True
    return any(p.match(t) for p in pats)
for p in glob.glob("src/*/*.luau"):
    if p.startswith("src/lang") or p.endswith("/Lang.luau"): continue
    for n, line in enumerate(open(p, encoding="utf8"), 1):
        if "warn(" in line or "assert(" in line or "error(" in line or "print(" in line: continue
        line = re.sub(r"--.*", "", line)
        for q in re.finditer(r'"((?:[^"\\]|\\.)*)"|`((?:[^`\\]|\\.)*)`', line):
            t = (q.group(1) or q.group(2) or "").replace("\\n", "\n")
            if not ok(re.sub(r"\{(?!name\})[^{}]*\}", "X1", t)): fail("немає в uk.luau:", f"{p}:{n}", repr(t))
print("мов:", len(codes), "рядків:", len(uk), "помилок:", bad)
sys.exit(bad > 0)
