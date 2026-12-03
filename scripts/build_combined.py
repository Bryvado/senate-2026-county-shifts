"""Build combined 2026 U.S. Senate county-level file from official uploads + backups."""
import csv, glob, io, os, re, zipfile, collections
from pathlib import Path
import pandas as pd
import openpyxl

D = str(Path(__file__).resolve().parents[1] / 'data')
S = D + '/2026_senate'
# AL step reads the county .xls files unzipped from data/2026_senate/AL/*.zip into $AL_XLS_DIR/al/
SCR = os.environ.get('AL_XLS_DIR', str(Path(__file__).resolve().parents[1] / 'tmp'))
rows = []  # dicts: state, county, candidate, party, votes, source, source_type

MAIN_IND = {'ID': 'achilles', 'NE': 'osborn', 'SD': 'bengs', 'MT': 'bodnar'}


def add(st, county, cand, party, votes, source, stype):
    votes = int(str(votes).replace(',', '').strip() or 0)
    rows.append(dict(state=st, county=str(county).strip(), candidate=str(cand).strip(),
                     party=str(party or '').strip(), votes=votes, source=source, source_type=stype))


# ---- AL: official precinct xls, sum precinct+absentee+provisional columns
for f in sorted(glob.glob(SCR + '/al/*.xls')):
    cty = re.search(r'ELECTION-(.+)\.xls', f).group(1).title()
    df = pd.read_excel(f, header=None)
    sen = df[df[0].astype(str).str.strip() == 'UNITED STATES SENATOR']
    for _, r in sen.iterrows():
        cand = str(r[2]).strip()
        if cand in ('Over Votes', 'Under Votes'):
            continue
        v = pd.to_numeric(r[3:], errors='coerce').fillna(0).sum()
        add('AL', cty, cand, r[1] if str(r[1]) != 'nan' else '', int(v), 'AL SOS precinct ZIP (uploaded)', 'official_uncertified')

# ---- AK: House districts as county equivalents
for x in csv.DictReader(open(S + '/AK/AK_2026_general_precinct_ENR_official.csv')):
    if x['Contest_title'] != 'U.S. Senator':
        continue
    m = re.match(r'District (\d+)', x['Precinct_name'])
    hd = int(m.group(1)) if m else int(x['Pct_Id'].split('-')[0])
    add('AK', f'House District {hd}', x['candidate_name'], x['Party_Code'] or 'NPA', x['total_votes'],
        'AK Division of Elections precinct CSV (uploaded)', 'official_uncertified')

# ---- FL: official county TXT
for x in csv.DictReader(open(S + '/FL/FL_20261103_ElecResultsFL_official.txt'), delimiter='\t'):
    if x['RaceCode'] == 'USS':
        add('FL', x['CountyName'], f"{x['CanNameFirst']} {x['CanNameLast']}", x['PartyCode'], x['CanVotes'],
            'FL DOS county TXT (uploaded)', 'official')

# ---- MA: towns
with open(S + '/MA/MA_2026_US_Senate_by_town_official_PD43.csv') as fh:
    rd = list(csv.reader(fh))
hdr, parties = rd[0], rd[1]
for r in rd[2:]:
    if not r or r[0] in ('', 'TOTALS', 'Total'):
        continue
    for i in range(3, len(hdr)):
        name = hdr[i]
        if name in ('Blanks', 'Total Votes Cast', ''):
            continue
        add('MA', r[0], name, parties[i] if i < len(parties) else '', r[i], 'MA electionstats town CSV (uploaded)', 'official')

# ---- MI: official by county TXT
with open(S + '/MI/MI_2026_general_by_county_official.txt') as fh:
    next(fh)
    for x in csv.DictReader(fh, delimiter='\t'):
        if (x['OfficeDescription'] or '').startswith('UNITED STATES SENATOR'):
            nm = f"{x['CandidateFirstName']} {x['CandidateLastName']}".strip()
            add('MI', x['CountyName'].title(), nm, x['PartyDescription'], x['CandidateVotes'],
                'MI SOS by-county TXT (uploaded)', 'official')


# ---- MT / NE: SOS "Results by county" xlsx
def sos_xlsx(path, sheet_pred, st, party_map, src):
    wb = openpyxl.load_workbook(path, read_only=True)
    ws = [wb[s] for s in wb.sheetnames if sheet_pred(s)][0]
    data = list(ws.iter_rows(values_only=True))
    hi = [i for i, r in enumerate(data) if r and r[1] == 'County'][0]
    hdr = data[hi]
    for r in data[hi + 1:]:
        if not r or not r[1] or str(r[1]).lower().startswith('total'):
            continue
        for j in range(2, len(hdr)):
            if hdr[j] is None or r[j] is None:
                continue
            nm = re.sub(r'\s+', ' ', str(hdr[j]).split('\n')[0]).strip()
            pty = str(hdr[j]).split('\n')[1].strip() if '\n' in str(hdr[j]) else party_map.get(nm, '')
            add(st, r[1], nm, pty, r[j], src, 'official_uncertified')


sos_xlsx(S + '/MT/MT_2026_general_by_county_unofficial_SOS.xlsx', lambda s: 'SENATOR' in s, 'MT', {},
         'MT SOS results xlsx (uploaded)')
sos_xlsx(S + '/NE/NE_2026_US_Senate_by_county_unofficial_SOS.xlsx', lambda s: True, 'NE',
         {'Pete Ricketts': 'Republican', 'Dan Osborn': 'Independent (petition)', 'Mike Marvin': 'Legal Marijuana NOW',
          'Chuck Conboy': 'America First', 'Robin Richards': 'Nebraska Working People'},
         'NE SOS results xlsx (uploaded)')

# ---- WV: Clarity detail.xlsx sheet '2'
z = zipfile.ZipFile(S + '/WV/WV_2026_general_clarity_detailxlsx.zip')
wb = openpyxl.load_workbook(io.BytesIO(z.read('detail.xlsx')), read_only=True)
data = list(wb['2'].iter_rows(values_only=True))
cands, sub = data[1], data[2]
wvparty = {'SHELLEY MOORE CAPITO': 'REP', 'RACHEL FETTY ANDERSON': 'DEM', 'S. MARSHALL WILSON': 'Constitution'}
for r in data[3:]:
    if not r[0] or str(r[0]).lower().startswith('total'):
        continue
    last = None
    for j in range(len(sub)):
        if cands[j] not in (None,):
            last = cands[j]
        if sub[j] == 'Total Votes':
            nm = last or 'Write-in'
            add('WV', r[0], nm, wvparty.get(nm, ''), r[j] or 0, 'WV Clarity detail.xlsx (uploaded)', 'official_uncertified')

# ---- TN / KY from pasted text
txt = open(S + '/_uploads_raw/pasted_TN_KY_IL_county_results.md').read()
tn_part, rest = txt.split('UNITED STATES SENATOR', 1)
ky_part, il_part = rest.split('County\tMargin', 1)
cty = None
for line in tn_part.splitlines()[1:]:
    p = line.split('\t')
    if len(p) == 1 and line.strip():
        cty = line.strip()
    elif len(p) >= 3 and p[0] != 'Candidate':
        add('TN', cty, p[0], p[1], p[2], 'TN SOS county breakdown (pasted by Bryson)', 'official_uncertified')
lines = [l.rstrip() for l in ky_part.splitlines()]
cty, cand = None, None
for i, l in enumerate(lines):
    m = re.match(r'^\s*([\d,]+) - \d+% of reported votes', l)
    if m:
        add('KY', cty, cand, {'Andy BARR': 'REP', 'Charles BOOKER': 'DEM', 'Christopher CAMPBELL': 'Kentucky Party'}.get(cand, ''),
            m.group(1), 'KY SOS results (pasted by Bryson)', 'official_uncertified')
    elif l.strip() and i + 1 < len(lines) and re.match(r'^\s*[\d,]+ - ', lines[i + 1]):
        cand = l.strip()
    elif l.strip():
        cty = l.strip()
# IL margins only -> separate file
il = []
for l in il_part.splitlines():
    p = l.split('\t')
    if len(p) >= 3 and re.match(r'(Stratton|Tracy) \+[\d.]+', p[1]):
        who, pts = p[1].split(' +')
        il.append(dict(state='IL', county=p[0], leader=who, margin_pts=float(pts),
                       signed_margin_dem_minus_rep=float(pts) if who == 'Stratton' else -float(pts),
                       total_votes=int(p[2].replace(',', '')), pct_in=p[3] if len(p) > 3 else ''))
with open(S + '/IL/IL_2026_US_Senate_county_MARGIN_ONLY_pasted.csv', 'w', newline='') as fh:
    w = csv.DictWriter(fh, fieldnames=list(il[0].keys()))
    w.writeheader(); w.writerows(il)

# ---- ME: official town xlsx -> county (+ statewide UOCAVA unit)
MEC = dict(AND='Androscoggin', ARO='Aroostook', CUM='Cumberland', FRA='Franklin', HAN='Hancock', KEN='Kennebec',
           KNO='Knox', LIN='Lincoln', OXF='Oxford', PEN='Penobscot', PIS='Piscataquis', SAG='Sagadahoc',
           SOM='Somerset', WAL='Waldo', WAS='Washington', YOR='York')
wb = openpyxl.load_workbook(S + '/ME/ME_2026_US_Senate_by_town_official_SOS_FINAL.xlsx', read_only=True)
metown = []
for r in list(wb['US Senate'].iter_rows(values_only=True))[4:]:
    if r[0] in MEC:
        lastc = r[0]; cty = MEC[r[0]]
    elif r[0] is None and r[1] and 'total' not in str(r[1]).lower() and r[1] != 'STATE UOCAVA' and isinstance(r[2], (int, float)):
        print('ME carry-forward', lastc, r[1]); r = (lastc,) + tuple(r[1:]); cty = MEC[lastc]
    elif r[1] == 'STATE UOCAVA':
        cty = 'State UOCAVA (not assigned to county)'
    else:
        if r[1] and isinstance(r[2], (int, float)):
            raise SystemExit(f'ME unhandled row {r}')
        continue
    for cand, pty, v in (('Susan M. Collins', 'REP', r[2]), ('Troy D. Jackson', 'DEM', r[3]), ('Others', '', r[4])):
        metown.append((r[0] or '', r[1], cand, pty, v or 0))
        add('ME', cty, cand, pty, v or 0, 'ME SOS town xlsx "US Senate - FINAL" (uploaded, rolled up)', 'official')
with open(S + '/ME/ME_2026_US_Senate_by_town_tidy.csv', 'w', newline='') as fh:
    w = csv.writer(fh); w.writerow(['county_code', 'town', 'candidate', 'party', 'votes']); w.writerows(metown)

# ---- NH: official town xlsx per county -> county
nhtown = []
zf = zipfile.ZipFile(S + '/NH/NH_2026_general_US_Senator_by_town_official_SOS.zip')
for nm in sorted(zf.namelist()):
    if 'us-senator' not in nm:
        continue
    wb = openpyxl.load_workbook(io.BytesIO(zf.read(nm)), read_only=True)
    data = list(wb[wb.sheetnames[0]].iter_rows(values_only=True))
    hi = [i for i, r in enumerate(data) if r[0] and 'COUNTY' in str(r[0])][0]
    hdr = data[hi]
    cty = str(hdr[0]).replace(' COUNTY', '').title()
    for r in data[hi + 1:]:
        if not r[0] or str(r[0]).upper().startswith('TOTAL'):
            continue
        for j in range(1, len(hdr)):
            if hdr[j] is None:
                continue
            h = str(hdr[j])
            cand, pty = (h.rsplit(',', 1) + [''])[:2] if ',' in h else (h, '')
            pty = {'d': 'DEM', 'r': 'REP', 'c': 'Constitution'}.get(pty.strip(), pty.strip())
            nhtown.append((cty, r[0], cand.strip(), pty, r[j] or 0))
            add('NH', cty, cand.strip(), pty, r[j] or 0, 'NH SOS town xlsx (uploaded, rolled up)', 'official_uncertified')
with open(S + '/NH/NH_2026_US_Senate_by_town_tidy.csv', 'w', newline='') as fh:
    w = csv.writer(fh); w.writerow(['county', 'town', 'candidate', 'party', 'votes']); w.writerows(nhtown)

# ---- MS: OCR of county PDFs (uploaded) -> county; flag counties whose printed total didn't reconcile
msr = [x for x in csv.DictReader(open(S + '/MS/MS_2026_precinct_results_OCR_from_county_PDFs.csv')) if x['contest'] == 'U.S. Senate']
CLEAN = ('county_total_match', 'ocr_alternate_total_match')
pct = collections.Counter()
for x in msr:
    if x['record_type'] == 'precinct_result':
        pct[(x['county'], x['candidate'])] += int(x['votes'] or 0)
mst = {(x['county'], x['candidate']): x for x in msr if x['record_type'] == 'county_total'}
flag = {c for (c, _), x in mst.items() if x['review_status'] not in CLEAN}
# Lawrence: checked by hand against the official recap PDF (uploaded Nov 25): 1877 / 2768 / 75, precincts sum to totals
flag -= {'Lawrence County'}
mstidy = []
for (c, cand), x in sorted(mst.items()):
    tot = int(x['votes']) if x['votes'] else None
    ps = pct[(c, cand)]
    use, how = (tot, 'printed county total') if tot is not None and (c not in flag or tot >= 0.5 * ps) else (ps, 'sum of OCR precinct values')
    mstidy.append(dict(county=c, candidate=cand, party=x['party'], votes_used=use, method=how, printed_total=x['votes'],
                       precinct_sum=ps, total_status=x['review_status'], county_needs_review=c in flag))
with open(S + '/MS/MS_2026_US_Senate_county_from_OCR.csv', 'w', newline='') as fh:
    w = csv.DictWriter(fh, fieldnames=list(mstidy[0].keys())); w.writeheader(); w.writerows(mstidy)
print('MS flagged counties (OCR file, reference only)', len(flag))
# MS used in combined: OpenElections county precinct files (vision-read from official PDFs, checked against printed TOTALs), all 82 counties
for f in sorted(glob.glob(S + '/MS/openelections_2026_precinct/20261103__ms__general__*__precinct.csv')):
    for x in csv.DictReader(open(f)):
        if x['office'] == 'U.S. Senate' and x['precinct'].strip().lower() not in ('total', 'totals'):
            add('MS', x['county'], x['candidate'], x['party'], x['votes'] or 0,
                'OpenElections MS precinct files from official county PDFs (Nov 24)', 'backup_openelections_from_official_pdf')

# ---- NC official derived
zf = zipfile.ZipFile(S + '/NC/NC_2026-11-03_general_results_precinct_ALL_CONTESTS_ncsbe_20261130.zip')
ncagg = collections.Counter()
with zf.open(zf.namelist()[0]) as fh:
    for x in csv.DictReader(io.TextIOWrapper(fh, encoding='latin-1'), delimiter='\t'):
        if x['Contest Name'] == 'US SENATE':
            ncagg[(x['County'].title(), x['Choice'], x['Choice Party'])] += int(x['Total Votes'] or 0)
for (c, cand, pty), v in ncagg.items():
    add('NC', c, cand, pty, v, 'NCSBE precinct ZIP, Nov 30 post-canvass version (rolled up)', 'official')
# ---- WY transcribed official
for x in csv.DictReader(open(S + '/WY/WY_2026_US_Senate_by_county_TRANSCRIBED_from_official_SOS_summary_pdf.csv')):
    add('WY', x['county'], 'Harriet Hageman', 'REP', x['hageman_rep'], 'WY SOS PDF (transcribed)', 'official')
    add('WY', x['county'], 'James Byrd', 'DEM', x['byrd_dem'], 'WY SOS PDF (transcribed)', 'official')
    add('WY', x['county'], 'Write-ins', '', x['write_ins'], 'WY SOS PDF (transcribed)', 'official')
# ---- OpenElections MN OK SC SD
for st in ['mn', 'ok', 'sc', 'sd']:
    for x in csv.DictReader(open(f'{D}/national/openelections_2026/20261103__{st}__general__county.csv')):
        if x['office'] == 'U.S. Senate' and x['candidate'].lower() not in ('over votes', 'under votes', 'overvotes', 'undervotes', 'blank'):
            add(st.upper(), x['county'], x['candidate'], x['party'], x['votes'] or 0, 'OpenElections (third-party)', 'backup_openelections')
# ---- MEDSL 2026-elections-official precinct parquet (ID, DE, LA)
for st in ['id', 'la']:  # DE now from the state's own county file (identical numbers)
    df = pd.read_parquet(f"{S}/_medsl_2026_official/{st}26.parquet")
    df = df[df['office'] == 'US SENATE']
    df = df.assign(v=pd.to_numeric(df['votes'], errors='coerce').fillna(0))
    if 'TOTAL' in set(df['mode']) and len(set(df['mode'])) > 1:
        df = df[df['mode'] == 'TOTAL']
    df = df[~df['candidate'].isin(['UNDERVOTES', 'OVERVOTES'])]
    for (c, cand, pty), v in df.groupby(['county_name', 'candidate', 'party_simplified'])['v'].sum().items():
        add(st.upper(), c.title(), cand.title(), pty, int(v), f'MEDSL 2026-elections-official ({st}26.parquet, from state official results)', 'medsl_official')
# ---- NJ certified (Dec 2) and OR unofficial (Dec 3) county files gathered via web reader; sums match statewide exactly
for st, f, stype in [('NJ', 'NJ/NJ_2026_US_Senate_county_NJDOS_official.csv', 'official_via_web_reader'),
                     ('OR', 'OR/OR_2026_US_Senate_county_ORSOS_unofficial_20261203.csv', 'official_uncertified_via_web_reader')]:
    for x in csv.DictReader(open(f"{S}/{f}")):
        add(st, x['county'], x['candidate'], x['party'], x['votes'], f'{st} state results, read via web reader (sums verified)', stype)
# ---- AR (Tally ENR API, isOfficial, Nov 24), RI (Enhanced Voting API, official, Nov 25; towns rolled up to 5 counties + Federal UOCAVA unit),
#      IL partial (9 county clerk canvasses) -- all read via web reader; AR/RI sums match statewide exactly
for st, f, src, stype in [
        ('AR', 'AR/AR_2026_US_Senate_county_tallyenr_official.csv', 'AR SOS Tally ENR API (official flag, Nov 24; read via web reader)', 'official_uncertified_via_web_reader'),
        ('RI', 'RI/RI_2026_US_Senate_county_rollup_enhancedvoting_official.csv', 'RI Board of Elections results API (official, Nov 25; towns rolled up; read via web reader)', 'official_via_web_reader'),
        ('IL', 'IL/IL_2026_US_Senate_county_from_clerks.csv', 'IL county clerk / election authority results (web reader or browser; see source_url in IL file)', 'official_partial_state'),
        ('CO', 'CO/CO_2026_US_Senate_county_clarity_certified.csv', 'CO SOS Clarity ENR (Certified 64/64, Dec 1; read in browser)', 'official_certified'),
        ('IA', 'IA/IA_2026_US_Senate_county_clarity_official.csv', 'Iowa SOS Clarity ENR (Official, certified 99/99; read in browser)', 'official_certified'),
        ('DE', 'DE/DE_2026_US_Senate_county_official.csv', 'Delaware Dept. of Elections county results (Wilmington + rest of New Castle combined; matches MEDSL exactly)', 'official')]:
    for x in csv.DictReader(open(f"{S}/{f}")):
        add(st, x['county'], x['candidate'], x['party'], x['votes'], src, stype)
# ---- usavote (third-party, built from state results feeds; county rows = [D, R, other, total])
import json
UV = {'KS': 'unofficial', 'NM': 'unofficial', 'VA': 'unofficial', 'GA': 'unofficial'}
for st, status in UV.items():
    d = json.load(open(f"{S}/_thirdparty_usavote/{st.lower()}_results-2026.json"))
    race = [r for r in d['races'] if r['id'] == 'u-s-senate'][0]
    dem = [c['name'] for c in race['candidates'] if c['party'] == 'DEM']
    rep = [c['name'] for c in race['candidates'] if c['party'] == 'REP']
    src = f"usavote repo from {d['meta']['resultsSource'].split(',')[0]} ({d['meta']['resultsUpdated']})"
    for cty, row in zip(d['counties'], race['counties']):
        add(st, cty['name'], dem[0] if dem else 'Democrat', 'DEM', row[0], src, f'backup_usavote_{status}')
        add(st, cty['name'], rep[0] if rep else 'Republican', 'REP', row[1], src, f'backup_usavote_{status}')
        add(st, cty['name'], 'All other candidates', '', row[2], src, f'backup_usavote_{status}')
# ---- pushbuild backups
have = {r['state'] for r in rows}
for x in csv.DictReader(open(D + '/national/pushbuild/senate_2026_all_states_pushbuild.csv')):
    if x['level'] == 'county' and x['state'] not in have and x['state'] not in ('MI',):
        add(x['state'], x['county'], x['candidate'], x['party'], x['votes'] or 0,
            f"pushbuild snapshot (third-party, {x['precinctsReporting']}/{x['precinctsTotal']} pcts)", 'backup_pushbuild_unofficial')


# ---- party grouping
def group(st, cand, party):
    c, p = cand.lower(), party.lower()
    if st in MAIN_IND and MAIN_IND[st] in c:
        return 'IND_MAIN'
    if p in ('dem', 'd', 'dfl', 'democratic', 'democrat', 'democratic party', 'democrat, working families') or p.startswith('democrat'):
        return 'DEM'
    if p in ('rep', 'r', 'republican', 'republican party') or p.startswith('republican'):
        return 'REP'
    return 'OTHER'


for r in rows:
    r['party_group'] = group(r['state'], r['candidate'], r['party'])

# ---- FIPS lookup from Heideman baseline (+ AK/manual)
def norm(s):
    import unicodedata
    s = unicodedata.normalize('NFKD', s).encode('ascii', 'ignore').decode()
    s = s.lower().replace('&', 'and').replace('saint ', 'st ').replace('st.', 'st').replace('ste.', 'ste')
    s = re.sub(r'\b(county|parish)\b', '', s)
    return re.sub(r'[^a-z0-9]', '', s)


fips = {}
for x in csv.DictReader(open(D + '/national/pmheideman_v1.0.0/senate_county_summary_1990_2024.csv')):
    if int(x['year']) >= 2016:
        fips[(x['state_po'], norm(x['county_name']))] = x['county_fips']
# 2020+ county list also from president file for states w/o recent senate
for x in csv.DictReader(open(D + '/national/pmheideman_v1.0.0/president_county_summary_1992_2024.csv')):
    if int(x['year']) >= 2020:
        fips.setdefault((x['state_po'], norm(x['county_name'])), x['county_fips'])
unmatched = collections.Counter()
for r in rows:
    k = (r['state'], norm(r['county']))
    f = fips.get(k)
    if not f and r['state'] == 'VA':
        f = fips.get((r['state'], norm(r['county'] + ' city'))) or fips.get((r['state'], norm(r['county'].replace(' City', ' city'))))
    if r['state'] in ('AK', 'MA'):
        f = None  # towns/house districts: no county FIPS
    r['county_fips'] = f or ''
    if not f and r['state'] not in ('AK', 'MA', 'RI'):
        unmatched[(r['state'], r['county'])] += 1

FIELDS = ['state', 'county', 'county_fips', 'candidate', 'party', 'party_group', 'votes', 'source', 'source_type']
out = S + '/combined/'
import os
os.makedirs(out, exist_ok=True)
rows.sort(key=lambda r: (r['state'], r['county'], -r['votes']))
with open(out + 'senate_2026_county_long.csv', 'w', newline='') as fh:
    w = csv.DictWriter(fh, fieldnames=FIELDS, extrasaction='ignore'); w.writeheader(); w.writerows(rows)

# summary
agg = collections.OrderedDict()
for r in rows:
    k = (r['state'], r['county'])
    a = agg.setdefault(k, dict(state=r['state'], county=r['county'], county_fips=r['county_fips'], dem_votes=0, rep_votes=0,
                               ind_main_votes=0, other_votes=0, total_votes=0, source=r['source'], source_type=r['source_type']))
    col = {'DEM': 'dem_votes', 'REP': 'rep_votes', 'IND_MAIN': 'ind_main_votes', 'OTHER': 'other_votes'}[r['party_group']]
    a[col] += r['votes']; a['total_votes'] += r['votes']
summ = list(agg.values())
for a in summ:
    opp = a['dem_votes'] + a['ind_main_votes']
    a['dem_or_main_challenger_two_party_share'] = round(opp / (opp + a['rep_votes']), 4) if opp + a['rep_votes'] else ''
with open(out + 'senate_2026_county_summary.csv', 'w', newline='') as fh:
    w = csv.DictWriter(fh, fieldnames=list(summ[0].keys())); w.writeheader(); w.writerows(summ)

# report
bys = collections.OrderedDict()
for a in summ:
    b = bys.setdefault(a['state'], dict(units=0, dem=0, rep=0, ind=0, oth=0, tot=0, src=a['source_type'], nofips=0))
    b['units'] += 1; b['dem'] += a['dem_votes']; b['rep'] += a['rep_votes']; b['ind'] += a['ind_main_votes']
    b['oth'] += a['other_votes']; b['tot'] += a['total_votes']; b['nofips'] += (a['county_fips'] == '')
for st, b in sorted(bys.items()):
    print(st, b)
print('unmatched', len(unmatched), list(unmatched)[:40])
print('IL margin rows', len(il))
