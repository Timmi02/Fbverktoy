#!/usr/bin/env python3
"""Oppdaterer oversettelsene i languages/ fra tekstene i programmet.

Kjør etter lazbuild:

    lazbuild fbverktoy.lpi && python3 lag_po.py

Kompilatoren skriver resourcestring-tekstene til lib/<cpu>-<os>/*.rsj. Herfra
lages languages/fbverktoy.pot (alle tekstene, på norsk), og hver
languages/fbverktoy.<språk>.po oppdateres som Lazarus-IDE-en gjør:

- nye tekster kommer med tom oversettelse
- en tekst som er endret på norsk, beholder den gamle oversettelsen, men
  merkes fuzzy, så den ikke brukes før den er sett over
- tekster som er fjernet fra programmet, tas bort

Til slutt skrives hvor mange tekster som mangler oversettelse per språk.
Med --mangler skrives også hvilke.
"""
import glob
import json
import os
import re
import sys

MAPPE = os.path.dirname(os.path.abspath(__file__))
SPRAK = os.path.join(MAPPE, 'languages')
NAVN = 'fbverktoy'
FORMAT = re.compile(r'%(\d+:)?-?(\d+)?(\.\d+)?[sdfgnmxpeu]', re.I)


def les_rsj():
    """Alle tekstene: liste av (navn, tekst) i rekkefølgen kompilatoren ga."""
    filer = sorted(glob.glob(os.path.join(MAPPE, 'lib', '*', '*.rsj')))
    if not filer:
        sys.exit('Fant ingen .rsj-filer i lib/. Kjør lazbuild først.')
    ut = []
    for fil in filer:
        with open(fil, encoding='utf-8') as f:
            data = json.load(f)
        for s in data['strings']:
            # sourcebytes er teksten slik den står i kildekoden (UTF-8);
            # value er feiltolket som Latin-1 når enheten ikke har codepage.
            tekst = bytes(s['sourcebytes']).decode('utf-8')
            ut.append((s['name'], tekst))
    return ut


def po_tekst(s):
    s = s.replace('\\', '\\\\').replace('"', '\\"').replace('\t', '\\t').replace('\r', '')
    if '\n' not in s:
        return '"' + s + '"'
    deler = s.split('\n')
    linjer = ['""']
    for i, d in enumerate(deler):
        if i < len(deler) - 1:
            linjer.append('"' + d + '\\n"')
        elif d:
            linjer.append('"' + d + '"')
    return '\n'.join(linjer)


def fra_po(s):
    ut = []
    i = 0
    while i < len(s):
        c = s[i]
        if c == '\\' and i + 1 < len(s):
            n = s[i + 1]
            ut.append({'n': '\n', 't': '\t', '"': '"', '\\': '\\'}.get(n, n))
            i += 2
        else:
            ut.append(c)
            i += 1
    return ''.join(ut)


def les_po(fil):
    """{navn: (msgid, msgstr, flagg)} fra en .po-fil."""
    poster = {}
    if not os.path.exists(fil):
        return poster
    navn, flagg, felt, verdier = None, '', None, {}

    def lagre():
        if navn is not None and 'msgid' in verdier:
            poster[navn] = (verdier.get('msgid', ''), verdier.get('msgstr', ''), flagg)

    with open(fil, encoding='utf-8') as f:
        for linje in f:
            linje = linje.rstrip('\n')
            if linje.startswith('#: '):
                lagre()
                navn, flagg, felt, verdier = linje[3:].strip(), '', None, {}
            elif linje.startswith('#, '):
                flagg = linje[3:].strip()
            elif linje.startswith('msgid '):
                felt = 'msgid'
                verdier[felt] = fra_po(linje[7:-1])
            elif linje.startswith('msgstr '):
                felt = 'msgstr'
                verdier[felt] = fra_po(linje[8:-1])
            elif linje.startswith('"') and felt:
                verdier[felt] += fra_po(linje[1:-1])
        lagre()
    return poster


def skriv(fil, tekster, gamle=None):
    linjer = ['msgid ""', 'msgstr "Content-Type: text/plain; charset=UTF-8"', '']
    mangler = []
    for navn, tekst in tekster:
        flagg = []
        if FORMAT.search(tekst):
            flagg.append('object-pascal-format')
        oversatt = ''
        if gamle is not None:
            if navn in gamle:
                g_id, g_str, g_flagg = gamle[navn]
                oversatt = g_str
                if g_id != tekst and g_str:
                    flagg.insert(0, 'fuzzy')
                elif 'fuzzy' in g_flagg and g_str:
                    flagg.insert(0, 'fuzzy')
            if not oversatt or 'fuzzy' in flagg:
                mangler.append((navn, tekst))
        linjer.append('#: ' + navn)
        if flagg:
            linjer.append('#, ' + ', '.join(flagg))
        if gamle is not None and navn in gamle and gamle[navn][0] != tekst and gamle[navn][1]:
            linjer.append('#| msgid ' + po_tekst(gamle[navn][0]).replace('\n', '\n#| '))
        linjer.append('msgid ' + po_tekst(tekst))
        linjer.append('msgstr ' + po_tekst(oversatt))
        linjer.append('')
    with open(fil, 'w', encoding='utf-8', newline='\n') as f:
        f.write('\n'.join(linjer))
    return mangler


def main():
    tekster = les_rsj()
    os.makedirs(SPRAK, exist_ok=True)
    skriv(os.path.join(SPRAK, NAVN + '.pot'), tekster)
    print(f'{NAVN}.pot: {len(tekster)} tekster')
    for po in sorted(glob.glob(os.path.join(SPRAK, NAVN + '.*.po'))):
        mangler = skriv(po, tekster, les_po(po))
        print(f'{os.path.basename(po)}: {len(tekster) - len(mangler)} oversatt, {len(mangler)} mangler')
        if '--mangler' in sys.argv:
            for navn, tekst in mangler:
                print(f'  {navn}: {tekst!r}')


if __name__ == '__main__':
    main()
