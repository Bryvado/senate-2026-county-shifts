"""County power-bill exposure from EIA Form 861 (via PUDL's public parquet files).

For each county: the utilities that serve it (EIA-861 service territory), whether
they sit in PJM, and how much their residential (bundled) price rose 2024 to 2025.
Utilities are weighted by their residential customers in the state, since the
service territory file lists which utilities serve a county but not how many
customers each has there.

Writes app/data/power_bills.csv. Run: python data-raw/08_power_bills.py
Needs duckdb. Downloads ~6 MB from PUDL's public S3 bucket (Catalyst Cooperative).
"""
import os, sys, urllib.request
import duckdb

PUDL = "https://s3.us-west-2.amazonaws.com/pudl.catalyst.coop/nightly/"
TABLES = ["out_eia861__yearly_utility_service_territory", "core_eia861__yearly_utility_data_rto",
          "core_eia861__yearly_sales"]
Y0, Y1 = 2024, 2025
here = os.path.dirname(os.path.abspath(__file__))
cache = os.path.join(here, "pudl"); os.makedirs(cache, exist_ok=True)
for t in TABLES:
    f = os.path.join(cache, t + ".parquet")
    if not os.path.exists(f):
        print("downloading", t); urllib.request.urlretrieve(PUDL + t + ".parquet", f)

con = duckdb.connect()
for t in TABLES:
    con.sql(f"create view {t.split('__')[1]} as select * from '{os.path.join(cache, t + '.parquet')}'")

out = con.sql(f"""
with terr as (
  select distinct county_id_fips fips, state, utility_id_eia uid
  from yearly_utility_service_territory where year(report_date) = {Y1}),
pjm as (  -- the RTO file lists each utility under its home state only, so match on id
  select distinct utility_id_eia uid from yearly_utility_data_rto
  where year(report_date) = {Y1} and rtos_of_operation = 'pjm'),
res as (
  select state, utility_id_eia uid, any_value(utility_name_eia) name,
    sum(case when year(report_date) = {Y1} and service_type in ('bundled', 'delivery') then customers end) cust,
    sum(case when year(report_date) = {Y0} and service_type = 'bundled' then sales_revenue end) /
      sum(case when year(report_date) = {Y0} and service_type = 'bundled' then sales_mwh end) / 10 p0,
    sum(case when year(report_date) = {Y1} and service_type = 'bundled' then sales_revenue end) /
      sum(case when year(report_date) = {Y1} and service_type = 'bundled' then sales_mwh end) / 10 p1
  from yearly_sales
  where customer_class = 'residential' and business_model = 'retail' and year(report_date) in ({Y0}, {Y1})
  group by 1, 2),
j as (
  select t.fips, t.state, t.uid, r.name, coalesce(r.cust, 0) w, r.p0, r.p1, p.uid is not null in_pjm
  from terr t left join res r using (state, uid) left join pjm p using (uid))
select fips, state,
  sum(w * in_pjm::int) / nullif(sum(w), 0) pjm_share,
  sum(case when p0 > 0 and p1 > 0 then w * p0 end) / nullif(sum(case when p0 > 0 and p1 > 0 then w end), 0) rate24,
  sum(case when p0 > 0 and p1 > 0 then w * p1 end) / nullif(sum(case when p0 > 0 and p1 > 0 then w end), 0) rate25,
  arg_max(name, w) main_utility, count(*) n_utilities
from j where fips is not null group by 1, 2 order by 1
""").df()
out["rate_change"] = 100 * (out.rate25 / out.rate24 - 1)
out = out.round({"pjm_share": 3, "rate24": 2, "rate25": 2, "rate_change": 1})
dest = os.path.join(here, "..", "app", "data", "power_bills.csv")
out.to_csv(dest, index=False)
print(len(out), "counties ->", dest)
