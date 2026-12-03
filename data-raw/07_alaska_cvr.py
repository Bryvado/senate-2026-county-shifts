"""Alaska 2026 cast vote records -> small tables for the app's Alaska tab.

Input: the Division of Elections' Dominion CVR export (CVR_Export.zip: one
CvrExport_N.json per batch plus *Manifest.json lookup tables).
Run from the repo root:  python3 data-raw/07_alaska_cvr.py path/to/CVR_Export.zip
Writes app/data/ak_rcv_rounds.csv, ak_rcv_flows.csv and ak_hd_cvr.csv.

Ranked-choice rules (AS 15.15.350): a ballot counts for its highest-ranked
continuing candidate; skipped ranks and repeat rankings are passed over; an
overvote (two candidates at one rank) makes the ballot inactive once reached.
Write-ins are eliminated together first, then the last-place candidate each
round, until two remain.
"""
import collections, csv, json, re, sys, zipfile

SENATE, GOV, HOUSE = 6, 5, 7
z = zipfile.ZipFile(sys.argv[1])
man = lambda n: json.loads(z.read(n).decode("utf-8-sig"))["List"]

cands = {c["Id"]: c for c in man("CandidateManifest.json")}
parties = {p["Id"]: p["Description"] for p in man("PartyManifest.json")}

def side(cid):
    """D, R or O for a candidate, from the party they are registered with."""
    c = cands.get(cid)
    if not c or c["Type"] == "WriteIn":
        return "O"
    p = " ".join(parties.get(a, "") for a in c["Affiliations"])
    return "D" if "Democrat" in p else "R" if "Republican" in p else "O"

def hd_of(pp):
    m = re.match(r"(\d\d)-", pp["ExternalId"]) or re.search(r"District (\d+)\b", pp["Description"])
    return "AK-HD%02d" % int(m.group(1)) if m else None

hd = {p["Id"]: hd_of(p) for p in man("PrecinctPortionManifest.json")}
assert all(hd.values()), [k for k, v in hd.items() if not v]

ballots = []                       # (hd, senate ranks, gov first, house first)
for name in z.namelist():
    if not name.startswith("CvrExport_"):
        continue
    for s in json.loads(z.read(name).decode("utf-8-sig"))["Sessions"]:
        rec = s["Modified"] if s.get("Modified") and s["Modified"].get("IsCurrent") else s["Original"]
        ranks, first = {}, {}
        for card in rec["Cards"]:
            for c in card["Contests"]:
                by = collections.defaultdict(set)
                for m in c["Marks"]:
                    if m["IsVote"]:
                        by[m["Rank"]].add(m["CandidateId"])
                if c["Id"] == SENATE:
                    ranks = by
                elif c["Id"] in (GOV, HOUSE):
                    r1 = by.get(1, set())
                    first[c["Id"]] = next(iter(r1)) if len(r1) == 1 else None
        if ranks:
            seq = tuple(tuple(sorted(ranks[r])) for r in range(1, max(ranks) + 1))
            ballots.append((hd[rec["PrecinctPortionId"]], seq, first.get(GOV), first.get(HOUSE)))

def choice(seq, alive):
    seen = set()
    for r in seq:
        if not r:
            continue                   # skipped rank
        if len(r) > 1:
            return "over"              # overvote: inactive from here
        if r[0] in seen or r[0] not in alive:
            seen.add(r[0]); continue
        return r[0]
    return None

sen = [c for c in cands.values() if c["ContestId"] == SENATE]
alive = {c["Id"] for c in sen}
label = {c["Id"]: c["Description"] for c in sen}
first_choice = [choice(b[1], alive) for b in ballots]
counted = [i for i, f in enumerate(first_choice) if f not in (None, "over")]

rounds, rnd = [], 0
while True:
    rnd += 1
    tally = collections.Counter(choice(ballots[i][1], alive) for i in counted)
    for cid in alive:
        rounds.append((rnd, label[cid], tally.get(cid, 0)))
    rounds.append((rnd, "Inactive ballots", tally.get(None, 0) + tally.get("over", 0)))
    if len(alive) <= 2:
        break
    wi = {c for c in alive if cands[c]["Type"] == "WriteIn"}
    out = wi if wi else {min(alive, key=lambda c: tally.get(c, 0))}
    alive -= out
final = {i: choice(ballots[i][1], alive) for i in counted}
finalists = sorted(alive, key=lambda c: -sum(1 for v in final.values() if v == c))

with open("app/data/ak_rcv_rounds.csv", "w", newline="") as f:
    w = csv.writer(f); w.writerow(["round", "candidate", "votes"]); w.writerows(rounds)

flows = collections.Counter()
for i in counted:
    to = final[i] if final[i] in alive else None
    flows[(label[first_choice[i]], label[to] if to else "Inactive ballots")] += 1
with open("app/data/ak_rcv_flows.csv", "w", newline="") as f:
    w = csv.writer(f); w.writerow(["first_choice", "final_round", "ballots"])
    for (a, b), n in sorted(flows.items()):
        w.writerow([a, b, n])

# House district table: first choices, final round, and ticket splitting
fD, fR = finalists if side(finalists[0]) == "D" else finalists[::-1]
rows = collections.defaultdict(collections.Counter)
for i, b in enumerate(ballots):
    r = rows[b[0]]
    r["ballots"] += 1
    fc = first_choice[i]
    if fc in (None, "over"):
        continue
    r["sen_counted"] += 1
    r["first_" + side(fc)] += 1
    fin = final.get(i)
    r["final_D" if fin == fD else "final_R" if fin == fR else "final_inactive"] += 1
    s = side(fc)
    for key, other in (("gov", b[2]), ("house", b[3])):
        if other is None or s == "O" or side(other) == "O":
            continue
        r[f"{key}_{s}{side(other)}"] += 1      # e.g. gov_DR = Senate D, Governor R
cols = ["ballots", "sen_counted", "first_D", "first_R", "first_O", "final_D", "final_R", "final_inactive",
        "gov_DD", "gov_DR", "gov_RD", "gov_RR", "house_DD", "house_DR", "house_RD", "house_RR"]
with open("app/data/ak_hd_cvr.csv", "w", newline="") as f:
    w = csv.writer(f); w.writerow(["fips"] + cols)
    for k in sorted(rows):
        w.writerow([k] + [rows[k][c] for c in cols])
print(f"{len(ballots)} ballots with a Senate contest, {len(counted)} counted, {rnd} rounds, {len(rows)} districts")
for r in rounds:
    if r[0] == rnd: print(r)
