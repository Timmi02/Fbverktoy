"""Gjør originalikonene fra ibtool (17x17 BMP) om til Pascal-kode for Fbverktoy (16x16 pikselkart)."""
import subprocess, sys, os
D = os.path.expanduser('~/Prosjekter/Delphi/ibtool3/icons/')
IKONER = [  # (konstant, fil, kommentar)
 ('ikIkkeNull', '111allow_nulls', '0? : NOT NULL'),
 ('ikBeregnet', '112calculated', 'Calc: beregnet felt'),
 ('ikSjekk', '113check_value', 'Chk: check'),
 ('ikStandard', '114default_value', 'Def.: standardverdi'),
 ('ikReferanse', '115references', 'Ref.: fremmednøkkel'),
 ('ikType', '116type', 'Type: datatype'),
 ('ikTegnsett', '211character_set', 'ChSet: tegnsett'),
 ('ikSortering', '212collate', 'Collat: sortering'),
 ('ikFelter', '541columns', 'Felter (Columns)'),
 ('ikPrimaerGruppe', '411primary_constraints', 'Primærnøkkel'),
 ('ikUnikGruppe', '412unique_constraints', 'Unike nøkler'),
 ('ikFremmedGruppe', '413referential_constraints', 'Fremmednøkler'),
 ('ikSjekkGruppe', '414check_constraints', 'Checks'),
 ('ikIndeksStig', '531index', 'Indeks'),
 ('ikIndeksSynk', '532index_descending', 'Synkende indeks'),
 ('ikIndeksUnik', '533index_unique', 'Unik indeks'),
 ('ikIndeksUnikSynk', '534index_descending_unique', 'Unik synkende indeks'),
 ('ikTriggerFor', '511trigger_before_insert', 'Trigger before insert'),
 ('', '512trigger_before_update', 'Trigger before update'),
 ('', '513trigger_before_delete', 'Trigger before delete'),
 ('', '514trigger_after_insert', 'Trigger after insert'),
 ('', '515trigger_after_update', 'Trigger after update'),
 ('', '516trigger_after_delete', 'Trigger after delete'),
]
# Del 2 (python3 lag_piksler.py 2): System-noden under databasen, lagt til etter feltikonene.
IKONER2 = [
 ('ikSystem', '99908system', 'Syst.: System'),
 ('ikStatistikk', '99910statistic', 'Statistikk'),
 ('ikValgPa', '99906check_on', 'Valg på (og Validering)'),
 ('ikValgAv', '99907check_off', 'Valg av'),
 ('ikBrukere', '418users', 'Brukere'),
 ('ikBruker', '99902user', 'Bruker'),
]
# Del 3 (python3 lag_piksler.py 3): Backup og restore under System.
IKONER3 = [
 ('ikSikkerhet', '417backup', 'Backup og restore'),
]
if len(sys.argv) > 1 and sys.argv[1] == '2':
    IKONER = IKONER2
if len(sys.argv) > 1 and sys.argv[1] == '3':
    IKONER = IKONER3
def les(fil):
    ppm = subprocess.run(['convert', D + fil + '.bmp', 'ppm:-'], capture_output=True, check=True).stdout
    deler = ppm.split(maxsplit=4)
    b, h = int(deler[1]), int(deler[2]); data = deler[4]
    return b, h, [[tuple(data[(y*b+x)*3:(y*b+x)*3+3]) for x in range(b)] for y in range(h)]
ut = []
for konst, fil, kommentar in IKONER:
    b, h, px = les(fil)
    bak = px[0][0]
    # Velg 16x16-utsnittet som mister færrest synlige piksler.
    best = None
    for dy in range(h - 15):
        for dx in range(b - 15):
            tapt = sum(1 for y in range(h) for x in range(b)
                       if px[y][x] != bak and not (dy <= y < dy+16 and dx <= x < dx+16))
            if best is None or tapt < best[0]:
                best = (tapt, dx, dy)
    tapt, dx, dy = best
    farger = []
    rader = []
    for y in range(dy, dy+16):
        r = ''
        for x in range(dx, dx+16):
            c = px[y][x]
            if c == bak:
                r += '.'
            else:
                if c not in farger: farger.append(c)
                r += chr(ord('a') + farger.index(c))
        rader.append(r)
    tc = ['TColor($%02X%02X%02X)' % (c[2], c[1], c[0]) for c in farger]
    print(f'{fil}: {b}x{h}, utsnitt {dx},{dy}, tapte piksler {tapt}, farger {len(farger)}', file=sys.stderr)
    ut.append(f'  {{ {konst or "(fortsatt)"}: {kommentar} ({fil}.bmp) }}')
    ut.append('  Piksler([')
    ut.append(',\n'.join(f"    '{r}'" for r in rader) + '],')
    ut.append('    [' + ', '.join(tc) + ']);')
print('\n'.join(ut))
