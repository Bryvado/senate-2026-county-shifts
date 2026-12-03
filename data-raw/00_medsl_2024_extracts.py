"""Small extracts from MIT Election Lab 2024 precinct returns.

Source: github.com/MEDSL/2024-elections-official, individual_states/{ma24,ak24}.zip
(clone with --sparse; unzip into $MEDSL24_DIR, default tmp/medsl24/).

Writes two committed files the panel build reads:
  data-raw/crosswalks/ma_town_county.csv   Massachusetts town -> county FIPS
  data-raw/crosswalks/ak_pres24_by_hd.csv  Alaska 2024 president by house district
Alaska reports by house district, not borough, and the 2022 district map was in
use in both 2024 and 2026, so 2024 president is a like-for-like baseline there.
"""
import os
import re
import pandas as pd

src = os.environ.get("MEDSL24_DIR", "tmp/medsl24")
out = "data-raw/crosswalks"
os.makedirs(out, exist_ok=True)

ma = pd.read_csv(f"{src}/ma24.csv", dtype=str)
ma["town"] = ma.precinct.str.replace(r"_ward.*$", "", regex=True).str.replace("_", " ").str.strip()
x = ma[["town", "county_fips", "county_name"]].drop_duplicates().sort_values("town")
assert not x.town.duplicated().any(), x[x.town.duplicated(keep=False)]
x.to_csv(f"{out}/ma_town_county.csv", index=False)

ak = pd.read_csv(f"{src}/ak24.csv", dtype=str)
p = ak[(ak.office == "US PRESIDENT") & ~ak.candidate.isin(["UNDERVOTES", "OVERVOTES"])].copy()
p["votes"] = pd.to_numeric(p.votes, errors="coerce").fillna(0)
p["grp"] = p.party_simplified.map({"DEMOCRAT": "dem", "REPUBLICAN": "rep"}).fillna("other")
g = p.groupby(["jurisdiction_name", "grp"]).votes.sum().unstack(fill_value=0).reset_index()
g["district"] = g.jurisdiction_name.str.extract(r"(\d+)").astype(float).astype("Int64")
g = g.dropna(subset=["district"])
g["total"] = g.dem + g.rep + g.other
g[["district", "dem", "rep", "other", "total"]].sort_values("district").to_csv(
    f"{out}/ak_pres24_by_hd.csv", index=False)
print(len(x), "MA towns;", len(g), "AK districts; AK total", int(g.total.sum()))
