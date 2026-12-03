# 2026 Senate county data sources

Researched 2026-11-24 (three weeks after the Nov 3 election). Towns, parishes, Alaska House districts and Virginia independent cities count as county equivalents. Every link in this file was opened by a research agent unless it is marked UNVERIFIED. The full table is also in `senate_2026_county_sources.csv` next to this file.

## The short version (first pass, Nov 24; see the Dec 3 section below for current status)

- **No national certified county file for 2026 exists yet.** You will need to stitch together official state files, OpenElections and the unofficial pushbuild snapshot, then join county names to FIPS codes.
- **Only 5 of 35 races are confirmed certified:** MN (Nov 19), MI (Nov 23), OK (Nov 10), SC (Nov 11), WY (Nov 10). GA and FL were probably certified (Nov 20 and Nov 17) but no document confirmed it. Most others certify between Nov 24 and Dec 10 (TX by Dec 7, OR by Dec 10, NJ by Dec 3, WV by Dec 3, OH around Dec 4, KS Dec 1, NE/MT/IA/CO around Nov 30).
- **This environment's network blocked downloads from almost every state election site,** plus Harvard Dataverse, Zenodo, census.gov and Wikipedia. Only GitHub and NC's S3 bucket worked. So many "official" files below are links that need a manual browser download.
- **Four races have no Democrat as the main challenger:** ID (Achilles, I), NE (Osborn, I), SD (Bengs, I; no Democrat at all) and MT (Bodnar, I, finished well ahead of the Democrat). A plain D-vs-R shift map needs special handling for these.

## Combined 2026 county file (updated Dec 3, fourth pass)

`data/2026_senate/combined/senate_2026_county_long.csv` (one row per candidate per county) and `senate_2026_county_summary.csv` (one row per county) now cover **all 35 races (Illinois partly) and 2,744 units**. 2,350 counties have FIPS codes; AK uses House districts and MA uses towns. Maine's and Rhode Island's overseas/federal-only votes are separate units. `source_type` says where each state came from.

| Source quality | States |
|---|---|
| Official file, certified or final | DE (state county file from Bryson, Wilmington folded into New Castle; same numbers as MEDSL), CO (certified Dec 1†), IA (certified†), FL, MA (towns), ME, MI, NC (post-canvass Nov 30), NJ (certified Dec 2*), RI (official Nov 25*, towns rolled up to counties), WY |
| MIT MEDSL official precinct files | ID, LA |
| Official but pre-certification | AK (House districts), AL, AR (Nov 24*), KY**, MT, NE, NH, OR (Dec 3*), TN**, WV |
| OpenElections (third-party) | MN, OK, SC, SD; MS (all 82 counties, read from official PDFs) |
| usavote repo (third-party, from state feeds, unofficial) | GA (Nov 7), KS (Nov 6, no provisionals), NM (Nov 6), VA (Nov 19) |
| pushbuild snapshot (third-party, Nov 6, unofficial) | OH, TX |
| Partial | IL: 24 of 102 counties (about 84% of the statewide vote) from county clerk and city election board results; Lake, Will, Kendall, Kankakee, Winnebago, McLean, Champaign and Peoria came from files Bryson downloaded; Rockford and Bloomington city boards added to Winnebago and McLean |

\* Read through a web page reader because the state sites block downloads here; every state-level table sums exactly to the official statewide totals.
† Read in Bryson's own browser on Dec 3 from the official results sites; Colorado and Iowa county sums equal the statewide totals exactly, and Cook (suburban clerk + Chicago board) equals the earlier Cook total exactly.
\*\* TN and KY came from text Bryson pasted; totals match statewide figures.

**Still missing:** 78 Illinois counties, all smaller counties (the largest are Adams, Williamson, Vermilion, Ogle, Henry, Whiteside, Jackson and Boone, each about 1.5% of the statewide vote or less). Some county results sites are not listed in the vendor's election index, so a direct link from the county is often needed.

**Couldn't be upgraded yet:** TX (canvass by Dec 7; feed too large to read), OH (statewide certification pending).

## National datasets

| Dataset | Status | Link / location |
|---|---|---|
| County Senate results 1990–2024 (Heideman v1.0.0, CC BY 4.0) | **Downloaded** | DOI 10.5281/zenodo.22976553; github.com/pmheideman/us-county-election-results. Files in `data/national/pmheideman_v1.0.0/` (`senate_county_summary_1990_2024.csv`, 37,283 county-years). 48 states only (no AK, HI, DC); special elections excluded; CT uses the old 8 counties; 1990–2014 only names the two major candidates. |
| MEDSL County Presidential Returns 2000–2024 | **Not downloaded** (Dataverse blocked) | doi:10.7910/DVN/VOQCHQ (Dataverse page UNVERIFIED; listed on electionlab.mit.edu/data, Aug 21 2025). Stand-in: `data/national/pmheideman_v1.0.0/president_county_summary_1992_2024.csv` (MEDSL-derived, 48 states). |
| Census CVAP 2020–2024 special tabulation | **Not downloaded** (census.gov blocked) | Released Jan 30 2026. CSV zip: https://www2.census.gov/programs-surveys/decennial/rdo/datasets/2024/2024-cvap/CVAP_2020-2024_ACS_csv_files.zip. The county table is inside the zip; use LNNUMBER 1 and CVAP_EST. CT appears as 9 planning regions, which won't match Heideman's 8 old counties. |
| pushbuild 2026 snapshot | **Downloaded** | `data/national/pushbuild/senate_2026_all_states_pushbuild.csv` (6,464 rows). Unofficial, as of Nov 6. |
| OpenElections 2026 | **Downloaded** (5 states) | `data/national/openelections_2026/` |
| Dave Leip's Atlas | Paid, not used | — |

## Missing or blocked, and why

- **IL:** state board hasn't posted the 2026 general. 9 counties came from clerk reports; the pasted margins for all 102 counties are in `data/2026_senate/IL/`.
- **Bad source to avoid:** historical.elections.virginia.gov/elections/view/169416 is labeled 2026 but contains the 2024 numbers.

## Per-state detail

### AK (Regular)

- **Official county results link:** https://www.elections.alaska.gov/enr/26GENR/results/GA_ENR_Precinct_State_of_Alaska.csv (precinct CSV); HD PDFs https://www.elections.alaska.gov/enr/26GENR/results/HD1.pdf ... HD40
- **Format:** CSV (precinct) + PDF by House District
- **Certified? (date):** No: unofficial; certification target Nov 25; DOJ suit dismissed, under appeal
- **Dem/Rep/Total present?:** Yes (DEM/REP/no party/write-in/total)
- **Registration link + date:** Reg_voters per precinct in results CSV (Nov 2026); party reports via https://www.elections.alaska.gov/research/statistics/ (specific report UNVERIFIED)
- **Backup source:** pushbuild (HD rows; election-night only; unusable)
- **Files in project data folder:** data/2026_senate/AK/ (official precinct CSV, uploaded; rolled up to House districts in combined file)
- **Notes:** UPLOADED Nov 24: aggregated to 40 House districts + 1 extra unit; file has no write-in rows (886 statewide). Use 40 House Districts as county equivalents (aggregate by Pct_Id prefix plus district absentee/early/question rows). Peltola (D) 50.1% vs Sullivan (R) 45.8%; D flip, no RCV rounds. No AK baseline in Heideman.

### AL (Regular (open))

- **Official county results link:** https://www2.alabamavotes.gov/electionNight/chooseCounty.aspx?ecode=1001305 (county HTML pages); precinct ZIP https://www.sos.alabama.gov/sites/default/files/election-data/2026-11/2026GeneralElectionPrecinctResults.zip (listed, contents UNVERIFIED)
- **Format:** County HTML; precinct ZIP
- **Certified? (date):** No: unofficial, 67/67 reporting; state canvass ~Nov 25
- **Dem/Rep/Total present?:** Yes (D/R/write-in/total)
- **Registration link + date:** https://www.sos.alabama.gov/sites/default/files/election-data/2026-11/ALVR-2026.xlsx (Nov 2026 folder; contents UNVERIFIED); no party registration
- **Backup source:** pushbuild (statewide only)
- **Files in project data folder:** data/2026_senate/AL/ (official precinct ZIP, uploaded; rolled up to 67 counties in combined file)
- **Notes:** UPLOADED Nov 24: official precinct ZIP parsed to county. Moore (R) 54.7% vs Wess (D) 45.2%, 1,678,372 votes. No county file; build from precinct ZIP or 67 county pages.

### AR (Regular)

- **Official county results link:** https://arkansas.tally-enr.com/#bucket=results&filter=Federal&contest=eafd140a-9378-43a2-bd6d-f8661524139b (JS app; county view UNVERIFIED)
- **Format:** Interactive ENR; downloads 'temporarily unavailable' per SOS
- **Certified? (date):** No: counties ~Nov 18, state deadline ~Dec 18
- **Dem/Rep/Total present?:** Yes (R/D/L/total)
- **Registration link + date:** http://www.sos.arkansas.gov/uploads/elections/VR_7-17-26.pdf (county PDF, Jul 17 2026); no formal party registration
- **Backup source:** pushbuild (75 counties complete; unofficial Nov 6)
- **Files in project data folder:** data/2026_senate/AR/AR_2026_US_Senate_county_tallyenr_official.csv (+ raw extract)
- **Notes:** PASS 3 (Dec 3): all 75 counties from the SOS Tally ENR API (isOfficial true, Nov 24; state certification ~Dec 18), read via web reader; sums match statewide exactly: Cotton 481,495 / Shoffner 377,108 / Wadlin 29,539. Cotton (R) 54.3%, Shoffner (D) 42.4%, Wadlin (L) 3.3%.

### CO (Regular)

- **Official county results link:** https://results.enr.clarityelections.com/CO/127407/ (opened in Bryson's browser Dec 3; county data from the page's own details.json, version 387525)
- **Format:** Clarity ENR (XLS/CSV/XML usually); XLSX abstract after certification
- **Certified? (date):** Yes: page shows Certified Results 100% (64 of 64); last updated Dec 1
- **Dem/Rep/Total present?:** Yes (D/R/FWD/LBR/UNI/APV/total)
- **Registration link + date:** https://www.coloradosos.gov/pubs/elections/VoterRegNumbers/2026/OctoberStatistics2026.xlsx (Oct 2026; layout UNVERIFIED)
- **Backup source:** pushbuild (64 counties, election night, incomplete); OpenElections CO 2026 folder (contents UNVERIFIED)
- **Files in project data folder:** data/2026_senate/CO/CO_2026_US_Senate_county_clarity_certified.csv (64 counties; sums equal statewide exactly)
- **Notes:** PASS 3 (Dec 3): no better source reachable. SOS certified Nov 27 (KUNC), but the archive has only a scanned statewide abstract PDF; Clarity ENR blocks automated clients. Still the election-night pushbuild snapshot. Partial count: Hickenlooper (D) 60.3%, Baisley (R) 35.5%. Re-pull after Nov 30.

### DE (Regular)

- **Official county results link:** https://elections.delaware.gov/results/enr/GE2026.html (By County view is JS; not read). Statewide JSON https://elections.delaware.gov/results/enr/Election_StatewideResults_ID_GE2026.json
- **Format:** HTML/JSON/Socrata CSV (statewide only obtained)
- **Certified? (date):** Official canvass appears done (JSON 'OFFICIAL' Nov 10); certification date UNVERIFIED
- **Dem/Rep/Total present?:** Statewide yes (D/R only); county split not obtained
- **Registration link + date:** https://elections.delaware.gov/voter/registrationtotals/pdfs/vrt_PP20261101.csv (Nov 1 2026, by county and party)
- **Backup source:** pushbuild (statewide only)
- **Files in project data folder:** data/2026_senate/_medsl_2026_official/ (MIT MEDSL 2026-elections-official, precinct parquet from state official results)
- **Notes:** PASS 2 (Dec 3): MEDSL precinct file from DE official results (added Dec 1); 3 counties. PASS 2 (Dec 3): county split for 3 counties from DE Dept of Elections official results (Nov 10) via usavote; sums match statewide. UPLOADED file is statewide only; county file STILL NEEDED (3 counties). Coons (D) 63.6% vs Katz (R) 36.4%. Only 3 counties; county split in JS ENR or Power BI.

### FL (Special)

- **Official county results link:** https://flelectionfiles.floridados.gov/enightfilespublic/20261103_ElecResultsFL.txt (county TXT, opened; also .xls)
- **Format:** Tab-delimited TXT / XLS (RaceCode USS; no total column)
- **Certified? (date):** Probably: Canvassing Commission scheduled Nov 17 2026 (confirmation UNVERIFIED)
- **Dem/Rep/Total present?:** Yes (R/D/NPA; total = sum)
- **Registration link + date:** https://files.floridados.gov/media/711259/1-party-by-county.pdf (Jul 20 2026 primary book closing; general book closing UNVERIFIED)
- **Backup source:** pushbuild (67 counties; from the official file)
- **Files in project data folder:** data/2026_senate/FL/ (official county TXT, uploaded) + pushbuild backup
- **Notes:** UPLOADED Nov 24: 67 counties; totals match FloridaElectionWatch. 6 rows show 0 precincts reporting but carry full votes. Moody (R) 50.9% vs Nixon (D) 48.0%. Baseline: 2024 regular race in Heideman (specials excluded).

### GA (Regular)

- **Official county results link:** https://results.sos.ga.gov/results/public/Georgia/elections/11032026GeneralAndSpecialElection (JS site; export UNVERIFIED)
- **Format:** Interactive results site (CSV/XLSX export usual; UNVERIFIED)
- **Certified? (date):** Probably certified ~Nov 20 (deadline); RLA confirmed results Nov 19; certification doc not found
- **Dem/Rep/Total present?:** Likely (not rendered)
- **Registration link + date:** SoS Active Voters Report (UNVERIFIED, would not load); no party registration
- **Backup source:** pushbuild (159 counties complete; unofficial Nov 6)
- **Files in project data folder:** data/2026_senate/_thirdparty_usavote/ (github.com/Johnesco/usavote, built from state results feeds; no license file)
- **Notes:** PASS 2 (Dec 3): usavote GA media export (Nov 7), essentially same as pushbuild. Ossoff (D) won vs Collins (R); turnout 4,209,807 ballots. No Senate runoff.

### IA (Regular (open))

- **Official county results link:** https://electionresults.iowa.gov/IA/127077/ (opened in Bryson's browser Dec 3; county data from details.json, version 387428)
- **Format:** PDF county canvass; precinct Excel likely
- **Certified? (date):** Yes: page shows Official Results, Certified 100% (99 of 99)
- **Dem/Rep/Total present?:** Yes (D/R/L/write-in/total; e.g., Black Hawk County auditor PDF)
- **Registration link + date:** https://data.iowa.gov/catalog/dataset/1013 (monthly by county and party, through Nov 1 2026; CSV URL UNVERIFIED)
- **Backup source:** pushbuild (99 counties; 93/99 complete Nov 6)
- **Files in project data folder:** data/2026_senate/IA/IA_2026_US_Senate_county_clarity_official.csv (99 counties; sums equal statewide exactly)
- **Notes:** PASS 3 (Dec 3): state certified Nov 24 with no changes from unofficial results (KCRG), but the canvass PDF is not at the usual path and the results site is blocked. Still pushbuild (93/99 counties complete). Turek (D) ~52.5% two-party vs Hinson (R); D flip.

### ID (Regular)

- **Official county results link:** https://results.voteidaho.gov/results/public/id/elections/nov2026 (JS); county pages https://results.voteidaho.gov/results/public/<name>-county-id/elections/nov2026
- **Format:** Interactive site; canvass PDF expected (primary model: archive.voteidaho.gov canvass_report PDF)
- **Certified? (date):** No: state canvass deadline Nov 24 (today); counties certified by Nov 12
- **Dem/Rep/Total present?:** R and total yes; NO Democrat (main challenger Independent Achilles)
- **Registration link + date:** https://voteidaho.gov/data-and-dashboards/voter-registration-totals/ (updated Nov 2 2026; no direct file link)
- **Backup source:** pushbuild (44 counties complete; unofficial)
- **Files in project data folder:** data/2026_senate/_medsl_2026_official/ (MIT MEDSL 2026-elections-official, precinct parquet from state official results)
- **Notes:** PASS 2 (Dec 3): MEDSL precinct file (added Dec 2), final count: Risch 402,979 / Achilles 239,422. Risch (R) ~56%, Achilles (I) ~33.5-36%. Needs special handling in a D-vs-R shift map.

### IL (Regular (open))

- **Official county results link:** https://www.elections.il.gov/electionoperations/ElectionVoteTotals.aspx (2026 General not posted yet)
- **Format:** ISBE results tool with download (format unconfirmed); PDF Vote Totals Book after canvass
- **Certified? (date):** No: local canvass Nov 24; state canvass early Dec (UNVERIFIED)
- **Dem/Rep/Total present?:** Yes once posted (by party)
- **Registration link + date:** https://elections.il.gov/VotingAndRegistrationSystems/RegistrationCounts.aspx (copy seen dated 6/6/2025, likely stale); no party registration
- **Backup source:** None verified (pushbuild has no IL Senate rows)
- **Files in project data folder:** data/2026_senate/IL/IL_2026_US_Senate_county_from_clerks.csv (24 of 102 counties, ~84% of statewide vote; source_url per row); raw uploads in IL/raw/uploads_dec3/; IL_2026_US_Senate_cook_parts.csv; margin-only file for all 102
- **Notes:** PASS 3 (Dec 3): 9 counties from county clerk canvass/summary reports (Bond, DeKalb, Grundy, Kane, LaSalle, Montgomery, Rock Island, St. Clair, Tazewell), read via web reader; each checks against the pasted margins (LaSalle differs: official count 1,170 votes higher). Chicago city (unofficial Nov 17) obtained but suburban Cook not, so no Cook row. 93 counties still missing. PASS 2 (Dec 3): ISBE still shows no 2026 general totals; county clerk sites blocked. Only partial lead: Chicago Board unofficial summary (Stratton 675,842 / Tracy 93,434). IL is the one state with no county vote counts. PASTED: 102 counties with margin points and total votes only, no candidate votes; source not recorded (if it came from NYT/AP, do not reuse). Not in combined vote file. Stratton (D) ~61%, Tracy (R) ~37% at 73% counted. ISBE rows are election authorities (e.g., Chicago separate from Cook); merge into counties.

### KS (Regular)

- **Official county results link:** https://kssos.org/elections/election-results.html (general not posted; expect 2026-General-Election-United-States-Senate-Precinct-Level-Results.xlsx); ENR https://ent.sos.ks.gov/kssos_ent.html (UNVERIFIED)
- **Format:** Precinct XLSX (sum to county) + statewide PDF
- **Certified? (date):** No: counties done Nov 17; State Board of Canvassers Dec 1 2026
- **Dem/Rep/Total present?:** Expected yes
- **Registration link + date:** https://kssos.org/elections/vr-statistics/2026/10-2026-Voter-Registration-Numbers-by-County.xlsx (Oct 2026; file not opened)
- **Backup source:** pushbuild (2 counties only)
- **Files in project data folder:** data/2026_senate/_thirdparty_usavote/ (github.com/Johnesco/usavote, built from state results feeds; no license file)
- **Notes:** PASS 2 (Dec 3): all 105 counties from KS SOS unofficial ENR (Nov 6) via usavote; excludes provisionals and write-ins. Hamilton 561,143 / Marshall 505,558 / Graham 33,195. Re-pull after Dec 1 certification when posted. Hamilton (D) ~53% vs Marshall (R) ~44.8% at 93%; D flip.

### KY (Regular (open))

- **Official county results link:** https://vrsws.sos.ky.gov/liveresults/PrecinctPdf/{countyNo} (unofficial precinct PDFs per county); archive https://elect.ky.gov/results/2020-2029/Pages/2026.aspx (General not posted)
- **Format:** PDF (precinct; sum to county)
- **Certified? (date):** No: all 'Unofficial'; certification date UNVERIFIED
- **Dem/Rep/Total present?:** Yes in precinct PDF (R/D/KY Party/write-in)
- **Registration link + date:** https://elect.ky.gov/Resources/Documents/voterstatscounty-November%20General%202026.pdf (county PDF; header says Sep 2026; by party)
- **Backup source:** None (no pushbuild KY)
- **Files in project data folder:** data/2026_senate/_uploads_raw/ (pasted county results) -> combined file
- **Notes:** PASTED by Bryson Nov 24: 120 counties (Barr 784,869 / Booker 612,357). Unofficial; source page not recorded. Barr (R) ~56% two-party vs Booker (D). Live site served inconsistent/stale data; wait for certified recap sheets.

### LA (Regular)

- **Official county results link:** https://voterportal.sos.la.gov/graphical (JS; CSV export); parish XML feed documented at https://voterportal.sos.la.gov/MediaSignup/XmlDetails (URLs UNVERIFIED)
- **Format:** CSV export / XML
- **Certified? (date):** UNVERIFIED
- **Dem/Rep/Total present?:** Yes (R/D/total)
- **Registration link + date:** Parish file likely at electionstatistics.sos.la.gov (UNVERIFIED; robots-blocked); LA has party registration
- **Backup source:** pushbuild (64 parishes; Nov 7)
- **Files in project data folder:** data/2026_senate/_medsl_2026_official/ (MIT MEDSL 2026-elections-official, precinct parquet from state official results)
- **Notes:** PASS 2 (Dec 3): MEDSL precinct file (added Dec 3) from LA SOS official results. PASS 2 (Dec 3): switched from pushbuild (Nov 6) to LA SOS official results (Nov 19) via usavote. First closed party primaries (May 16 / runoff Jun 27; Cassidy lost primary). Letlow (R) 50.9% vs Davis (D) 49.1%. Dec 12 runoff is not Senate.

### MA (Regular)

- **Official county results link:** https://electionstats.state.ma.us/elections/download/173531/precincts_include:0/ (town CSV, opened); page with county rollup https://electionstats.state.ma.us/elections/view/173531/
- **Format:** CSV (two-line header; quoted thousands)
- **Certified? (date):** Posted on 'Certified Election Results' site; certification date UNVERIFIED
- **Dem/Rep/Total present?:** Yes (D/R/others/blanks/total)
- **Registration link + date:** https://www.sec.state.ma.us/divisions/elections/research-and-statistics/hub-content/2026-state-reg.xlsx (Nov 2026; by county/town/party; not read)
- **Backup source:** Official file is clean; pushbuild has no Senate rows
- **Files in project data folder:** data/2026_senate/MA/ (official town CSV, uploaded)
- **Notes:** UPLOADED Nov 24: 351 towns; no county FIPS (town-level units). Markey (D) 63.7% vs Deaton (R) 31.7%. Official town CSV rolls up to 14 counties.

### ME (Regular)

- **Official county results link:** https://www.maine.gov/sos/elections-voting/election-results-data (2026 General not posted yet)
- **Format:** Expected XLSX by town with county totals
- **Certified? (date):** UNVERIFIED (certification ~Nov 23 expected)
- **Dem/Rep/Total present?:** Not checked
- **Registration link + date:** https://www.maine.gov/sos/elections-voting/voter-data (latest E&R 3.7.26 xlsx by county/town/party; UNVERIFIED file)
- **Backup source:** None (no pushbuild ME)
- **Files in project data folder:** data/2026_senate/ME/ (official SOS town xlsx "US Senate - FINAL", uploaded; tidy town CSV; rolled up to 16 counties in combined file)
- **Notes:** UPLOADED Nov 24: final town results; Jackson (D) 379,629 vs Collins (R) 338,596; 4,878 state UOCAVA votes kept as a separate unit. Jackson (D) 53.3% vs Collins (R) 46.7% (preliminary); D flip; no RCV rounds needed. Towns are county equivalents. Town data MISSING.

### MI (Regular (open))

- **Official county results link:** https://mvic.sos.state.mi.us/votehistory/Index?type=C&electionDate=11-3-2026 (county tool; could not load, UNVERIFIED)
- **Format:** Web tool (export UNVERIFIED)
- **Certified? (date):** YES: Board of State Canvassers certified Nov 23 2026
- **Dem/Rep/Total present?:** UNVERIFIED
- **Registration link + date:** 2025 county PDF only (https://www.michigan.gov/sos/-/media/Project/Websites/sos/Election-Results-and-Statistics/Registered-Voter-Count/2025-Registered-Voter-Count.pdf); no party registration
- **Backup source:** None (pushbuild has no MI Senate rows)
- **Files in project data folder:** data/2026_senate/MI/ (official by-county TXT + turnout, uploaded)
- **Notes:** UPLOADED Nov 24: 83 counties, certified. El-Sayed (D) ~52.6% vs Rogers (R) ~45.5%. County data needs manual export.

### MN (Regular (open))

- **Official county results link:** https://electionresultsfiles.sos.mn.gov/20261103/ussenatecty.txt (county file, opened); precinct: .../ussenatepct.txt
- **Format:** Semicolon-delimited TXT; no header (county code f2; candidate f8; party f11; votes f14; total f16)
- **Certified? (date):** YES: State Canvassing Board certified Nov 19 2026
- **Dem/Rep/Total present?:** Yes (DFL/R/IND/LIB/write-in/total)
- **Registration link + date:** https://sos.mn.gov/election-administration-campaigns/data-maps/voter-registration-counts (HTML table by county as of Nov 2 2026); no party registration
- **Backup source:** OpenElections MN 2026 county file; pushbuild (87 counties, Nov 4)
- **Files in project data folder:** data/national/openelections_2026/; data/national/pushbuild/
- **Notes:** Flanagan (DFL) 53.7% vs Tafoya (R) 43.6%. Official file host blocked from this environment; download manually.

### MS (Regular)

- **Official county results link:** Not found. https://www.sos.ms.gov/elections-voting/election-results/2026/2026-general-election-results is empty
- **Format:** Expected PDF county recapitulations
- **Certified? (date):** County-certified by Nov 13 2026; state certification document UNVERIFIED
- **Dem/Rep/Total present?:** Unknown
- **Registration link + date:** https://www.sos.ms.gov/sites/default/files/active-voter-count-reports/2026October%20Voter%20Count%20Red.pdf (Oct 2026 active voters by county); no party registration
- **Backup source:** None (no pushbuild MS; OpenElections notes only)
- **Files in project data folder:** data/2026_senate/MS/openelections_2026_precinct/ (OpenElections, all 82 counties, read from official county PDFs and checked against printed totals); earlier OCR upload kept for reference
- **Notes:** PASS 2 (Dec 3): switched to OpenElections; all 82 counties; Colom 480,153 / Hyde-Smith 472,122 / Pinkins 20,469. The OCR upload had misreads in 5 counties (Copiah, Neshoba, Quitman, Tippah, Walthall, plus Jackson Pinkins). UPLOADED Nov 25: OCR of county result PDFs, 73 of 82 counties (missing Amite, Attala, Grenada, Hancock, Harrison, Hinds, Lincoln, Simpson, Stone). Covered counties total 770,097 of ~971,660 statewide. 29 counties flagged because the printed county total did not reconcile with the OCR precinct values. Colom (D) 49.3% vs Hyde-Smith (R) 48.6%, Pinkins (I) 2.1%; D flip. County data MISSING.

### MT (Regular (open))

- **Official county results link:** https://electionresults.mt.gov/ResultsSW.aspx?type=CTYALL&cty=NN&map=CTY (56 county HTML pages); export https://electionresults.mt.gov/ResultsExport.aspx (button; format unstated)
- **Format:** HTML per county + button export
- **Certified? (date):** No: 727/728 precincts; recount flag on Senate; state canvass ~Nov 30 2026
- **Dem/Rep/Total present?:** Yes (R/D/L/Ind/total; no write-ins)
- **Registration link + date:** No county 2026 general file; https://sosmt.gov/elections/regvotercounty/ (UNVERIFIED); county counts in 2026 primary canvass PDF; no party registration
- **Backup source:** None (no pushbuild MT)
- **Files in project data folder:** data/2026_senate/MT/ (official SOS county xlsx, uploaded)
- **Notes:** UPLOADED Nov 24: 56 counties; 727/728 precincts; no write-ins. Alme (R) 48.2%, Bodnar (I) 37.7%, Bankhead (D) 12.3%. Main challenger independent; D-vs-R shift distorted.

### NC (Regular (open))

- **Official county results link:** https://s3.amazonaws.com/dl.ncsbe.gov/ENRS/2026_11_03/results_pct_20261103.zip (official, downloaded)
- **Format:** ZIP of tab-delimited precinct TXT (all contests)
- **Certified? (date):** County canvass Nov 13; State Board certification Nov 24 2026 11am (not yet confirmed)
- **Dem/Rep/Total present?:** Yes (D/R/L/G; total = sum)
- **Registration link + date:** https://s3.amazonaws.com/dl.ncsbe.gov/ENRS/2026_11_03/voter_stats_20261103.zip (Nov 3 2026, downloaded; county x party roll-up made)
- **Backup source:** pushbuild (100 counties)
- **Files in project data folder:** data/2026_senate/NC/ (NCSBE precinct ZIP re-pulled, Nov 30 post-canvass version)
- **Notes:** PASS 2 (Dec 3): NCSBE file updated Nov 30 after state canvass; Cooper 2,480,649 / Whatley 1,648,867. Cooper (D) 58.8% vs Whatley (R) 39.1%; D flip. Complete; re-pull after certification.

### NE (Regular)

- **Official county results link:** https://electionresults.nebraska.gov/ResultsSW.aspx?type=CTYALL&cty=NN&map=CTY (93 county HTML pages); Senate export via SearchResults.aspx?ID=148 (UNVERIFIED)
- **Format:** HTML + button export; canvass book PDF after Nov 30
- **Certified? (date):** No: unofficial; State Board of Canvassers Nov 30 2026
- **Dem/Rep/Total present?:** R, Independent (Osborn), minor parties, total; NO Democrat
- **Registration link + date:** https://sos.nebraska.gov/sites/default/files/doc/elections/vrstats/2026VR/Statewide-November-2026.pdf (Nov 1 2026, by county and party)
- **Backup source:** pushbuild (statewide only)
- **Files in project data folder:** data/2026_senate/NE/ (official SOS county xlsx, uploaded)
- **Notes:** UPLOADED Nov 24: 93 counties, unofficial pre-canvass. Ricketts (R) 49.8% vs Osborn (I) 44.2%. Needs special handling.

### NH (Regular (open))

- **Official county results link:** https://www.sos.nh.gov/2026-general-election-results (UNVERIFIED; could not load)
- **Format:** Expected PDF/XLSX by town (sum to county)
- **Certified? (date):** UNVERIFIED
- **Dem/Rep/Total present?:** Expected yes (D/R/other/total)
- **Registration link + date:** Names on Checklist by town (2026 file not found, UNVERIFIED); NH has party registration
- **Backup source:** None clean (DDHQ town table free to view but commercial)
- **Files in project data folder:** data/2026_senate/NH/ (official SOS town xlsx per county, uploaded; tidy town CSV; rolled up to 10 counties in combined file)
- **Notes:** UPLOADED Nov 24: Pappas (D) 356,425 vs Sununu (R) 268,682, matches DDHQ; certification status still UNVERIFIED. Pappas (D) 55.9% vs Sununu (R) 42.2% (DDHQ, unofficial). Towns are county equivalents. Town data MISSING from open sources.

### NJ (Regular)

- **Official county results link:** None posted by state yet; county Clarity sites linked from https://www.nj.gov/state/elections/election-night-results.shtml (UNVERIFIED)
- **Format:** State certified PDF expected after Dec 3; county Clarity exports
- **Certified? (date):** No: county boards Nov 18; Board of State Canvassers by Dec 3 2026
- **Dem/Rep/Total present?:** Not yet (backup has D/R/other/total)
- **Registration link + date:** https://nj.gov/state/elections/assets/pdf/svrs-reports/2026/2026-1103-voter-registration-by-county.pdf (Nov 3 2026, by county and party)
- **Backup source:** pushbuild (4 counties only)
- **Files in project data folder:** data/2026_senate/NJ/NJ_2026_US_Senate_county_NJDOS_official.csv
- **Notes:** PASS 2 (Dec 3): certified county results ("12/02/2026 Official List" PDF at nj.gov/state/elections/assets/pdf/election-results/2026/2026-official-general-results-us-senate.pdf), all 21 counties, read via a web page reader (curl blocked); every candidate sums exactly to the printed statewide totals. Booker (D) won vs Murphy (R); no reliable statewide totals found. County data MISSING until Dec 3.

### NM (Regular)

- **Official county results link:** https://electionresults.sos.nm.gov/resultsCSV.aspx?text=All&type=FED&map=CTY (export listed; contents UNVERIFIED)
- **Format:** 'CSV' export served as binary (likely Excel)
- **Certified? (date):** No: unofficial (2204/2204 precincts); State Canvassing Board Nov 24 2026 (today)
- **Dem/Rep/Total present?:** Statewide yes (D/R/total); county UNVERIFIED
- **Registration link + date:** https://www.sos.nm.gov/voting-and-elections/data-and-maps/voter-registration-statistics/2026-voter-registration-data/ (Jan-Oct 2026; file links UNVERIFIED)
- **Backup source:** pushbuild (statewide only)
- **Files in project data folder:** data/2026_senate/_thirdparty_usavote/ (github.com/Johnesco/usavote, built from state results feeds; no license file)
- **Notes:** PASS 2 (Dec 3): all 33 counties from NM SOS unofficial results (Nov 6 9:55am) via usavote; Lujan 458,756 / Marker 266,434 (final statewide is ~300 votes higher). UPLOADED Media.csv is statewide only; county file STILL NEEDED (resultsCSV.aspx?type=FED&map=CTY). Lujan (D) 63.3% vs Marker (R) 36.7%. Needs manual export download.

### OH (Special)

- **Official county results link:** https://liveresults.ohiosos.gov/ (unofficial); official XLSX expected after certification at https://www.ohiosos.gov/elections/election-results-and-data/2026-election-results/ (UNVERIFIED)
- **Format:** XLSX expected
- **Certified? (date):** No: county canvass by Nov 24; SOS certification ~Dec 4 2026
- **Dem/Rep/Total present?:** Yes in backup (D/R/L/Ind/write-in/total)
- **Registration link + date:** No official county file found (UNVERIFIED); no party registration
- **Backup source:** pushbuild (88 counties; sums match)
- **Files in project data folder:** data/2026_senate/OH/ (backup) and data/national/pushbuild/
- **Notes:** PASS 3 (Dec 3): counties certified Nov 24-25; statewide certification pending; official canvass not posted and live feed unreachable. Still pushbuild. Brown (D) 50.0% vs Husted (R) 45.1%; D flip. Baseline: 2024 regular race.

### OK (Regular (open))

- **Official county results link:** https://results.okelections.us/OKER/?elecDate=20261103 (export tab; UNVERIFIED, host blocked)
- **Format:** ZIP of CSVs per state page
- **Certified? (date):** YES: certified Nov 10 2026 (counties Nov 6)
- **Dem/Rep/Total present?:** Yes (R/D/L/2 Ind; absentee/early/eday splits)
- **Registration link + date:** https://oklahoma.gov/content/dam/ok/en/elections/voter-registration-statistics/2026-vr-statistics/2026-11-01-vrstats-county.pdf (Nov 1 2026, by county and party)
- **Backup source:** OpenElections OK 2026 (77 counties; matches certified totals)
- **Files in project data folder:** data/2026_senate/OK/ and data/national/openelections_2026/
- **Notes:** Hern (R) 57.2% vs Thomas (D) 39.3%.

### OR (Regular)

- **Official county results link:** https://results.oregonvotes.gov/ResultsExport.aspx (form export; not submitted, UNVERIFIED)
- **Format:** CSV/XLS/XML via form; abstract PDF after certification
- **Certified? (date):** No: counties by Nov 30; SoS certifies by Dec 10 2026
- **Dem/Rep/Total present?:** Statewide yes; county UNVERIFIED
- **Registration link + date:** https://sos.oregon.gov/elections/Documents/registration/2026-september.pdf (Sep 2026, by county and party)
- **Backup source:** None (no pushbuild or OpenElections OR file)
- **Files in project data folder:** data/2026_senate/OR/OR_2026_US_Senate_county_ORSOS_unofficial_20261203.csv
- **Notes:** PASS 2 (Dec 3): all 36 counties from the OR SOS results JSON feed (updated Dec 3 7:15am PT, all precincts; certification by Dec 10), read via a web page reader; sums match statewide exactly (Merkley 1,151,954 / Smith 762,717). UPLOADED file is statewide only; county export STILL NEEDED (ResultsExport.aspx, choose each county or the county-level export). Merkley (D) 58.1% vs Smith (R) 38.6%. County data MISSING; manual export needed.

### RI (Regular)

- **Official county results link:** https://electionresults.ri.gov/results/public/rhodeisland/elections/2026StatewideGeneralElection (JS app; town view/export UNVERIFIED)
- **Format:** Interactive results app (format UNVERIFIED)
- **Certified? (date):** UNVERIFIED (no certification date found)
- **Dem/Rep/Total present?:** Yes in backup (D/R/Ind/write-in/total)
- **Registration link + date:** No official town-level file found (UNVERIFIED); RI has party registration
- **Backup source:** pushbuild (39 towns + 'Federal' row; sums match statewide)
- **Files in project data folder:** data/2026_senate/RI/ (town file with county_of_town, county rollup, raw extract)
- **Notes:** PASS 3 (Dec 3): all 39 towns + Federal UOCAVA unit from the RI Board of Elections results API (official, Nov 25), read via web reader; sums match statewide exactly (Reed 240,707 / McKay 105,459). Combined file now uses the 5-county rollup (with FIPS) plus a separate Federal unit. Towns are county equivalents; drop or keep 'Federal' unit. Reed (D) 66.8%, McKay (R) 29.3%, Bahry (I) 3.8%.

### SC (Regular)

- **Official county results link:** https://www.enr-scvotes.org/SC/127300/web.345435/#/summary (Clarity; could not load, UNVERIFIED); recount https://www.enr-scvotes.org/SC/127592/
- **Format:** Clarity ENR (detail XLS/XML zip usual; UNVERIFIED)
- **Certified? (date):** YES: certified Nov 11 2026 (https://scvotes.gov/state-election-commission-certifies-2026-statewide-general-election/)
- **Dem/Rep/Total present?:** Yes (D/R/Lib/Con/write-in/total)
- **Registration link + date:** https://scvotes.gov/wp-content/uploads/2026/11/VR-Totals-Race-County-Gender-Age-2026-11-2.xlsx (Nov 2 2026; not read); no party registration
- **Backup source:** OpenElections SC 2026 county file; pushbuild (46 counties, pre-cert)
- **Files in project data folder:** data/national/openelections_2026/; data/national/pushbuild/
- **Notes:** Andrews (D) 51.1% vs Darline Graham (R) 46.6%; D flip (sources say Lindsey Graham died July 2026, replacement nominee).

### SD (Regular)

- **Official county results link:** https://electionresults.sd.gov/ResultsExport.aspx? (per-county exports via form postback; format UNVERIFIED); Senate page http://electionresults.sd.gov/SearchResults.aspx?ID=216
- **Format:** ENR export (UNVERIFIED); canvass PDF expected
- **Certified? (date):** No/UNVERIFIED: site still 'Unofficial'; no general canvass posted
- **Dem/Rep/Total present?:** R, Independent, total; NO Democrat
- **Registration link + date:** https://sdsos.gov/elections-voting/upcoming-elections/voter-registration-totals/2026%20Voter%20Registration/StatewideVotersByCounty_11.3.2026.pdf (Nov 3 2026, by county and party)
- **Backup source:** OpenElections SD 2026 county file (pushbuild statewide only)
- **Files in project data folder:** data/national/openelections_2026/
- **Notes:** Rounds (R) 60.5% vs Bengs (I) 39.5%. No Democrat; needs special handling.

### TN (Regular)

- **Official county results link:** Not found. https://sos.tn.gov/elections/results has no Nov 2026 entry; elections.tn.gov ENR showed only May/Aug results
- **Format:** Expected PDF/XLSX by county after certification
- **Certified? (date):** UNVERIFIED (no certification notice found)
- **Dem/Rep/Total present?:** Expected yes (D/R/8 independents)
- **Registration link + date:** No statewide county file found (UNVERIFIED); no party registration
- **Backup source:** None (no pushbuild TN file)
- **Files in project data folder:** data/2026_senate/_uploads_raw/ (pasted county breakdown) -> combined file
- **Notes:** PASTED by Bryson Nov 24: 95 counties, sums match statewide (Hagerty 1,138,436). Source page not recorded; looks like TN SOS ENR. Hagerty (R) 55.1% vs Bradshaw (D) 42.9%. County data currently MISSING.

### TX (Regular (open))

- **Official county results link:** https://electionresults.sos.state.tx.us/results.html (statewide); county app https://goelect.txelections.civixapps.com/ivis-enr-ui/races (JS; UNVERIFIED)
- **Format:** Civix ENR (county export UNVERIFIED)
- **Certified? (date):** No: state canvass window Nov 21-Dec 7 2026
- **Dem/Rep/Total present?:** Yes (D/R/Lib/write-in/total)
- **Registration link + date:** https://www.sos.state.tx.us/elections/historical/nov2026.shtml (Nov 2026 HTML table by county); no party registration
- **Backup source:** pushbuild (254 counties; sums match official statewide)
- **Files in project data folder:** data/national/pushbuild/
- **Notes:** PASS 3 (Dec 3): Civix API reachable via web reader but returns one large base64 blob that gets truncated; state canvass by Dec 7. Still pushbuild. Talarico (D) 55.1% vs Paxton (R) 43.0%; D flip.

### VA (Regular)

- **Official county results link:** https://www.elections.virginia.gov/resultsreports/election-results/ (unofficial; JSON listed); ENR https://enr.elections.virginia.gov/results/public/virginia/elections/2026-November-General (UNVERIFIED). AVOID historical.elections.virginia.gov/elections/view/169416 (contains 2024 numbers)
- **Format:** JSON (UNVERIFIED); CSV archive ends 2023
- **Certified? (date):** No: State Board certifies by Dec 7 2026
- **Dem/Rep/Total present?:** Yes in backup (D/R/write-in/total)
- **Registration link + date:** https://elections.es.virginia.gov/media/registration-statistics/2026/08/pdf/Monthly_LocalityStatistics_2026_09_01_053218.pdf (Sep 1 2026, by locality); no party registration
- **Backup source:** pushbuild (133 localities; sums match)
- **Files in project data folder:** data/2026_senate/_thirdparty_usavote/ (github.com/Johnesco/usavote, built from state results feeds; no license file)
- **Notes:** PASS 2 (Dec 3): switched from pushbuild (Nov 6) to VA ELECT media export (Nov 19, still pre-certification) via usavote. Warner (D) 61.3% vs Mizusawa (R) 38.5%. Independent cities are county equivalents.

### WV (Regular)

- **Official county results link:** https://results.enr.clarityelections.com/WV/127496/web.345435/#/summary (Clarity; blocks automated requests; UNVERIFIED)
- **Format:** Clarity detail XLS/CSV zip (UNVERIFIED)
- **Certified? (date):** No: counties send results to SOS by Dec 3 2026
- **Dem/Rep/Total present?:** UNVERIFIED
- **Registration link + date:** https://sos.wv.gov/media/804/download?inline (Oct 13 2026, by county and party)
- **Backup source:** 
- **Files in project data folder:** data/2026_senate/WV/ (Clarity detail.xlsx, uploaded)
- **Notes:** UPLOADED Nov 24: 55 counties, total 457,611 (file dated Nov 16; turnout ~38% of registered per same file). Capito (R) ~58% vs Anderson (D) ~38%. County data MISSING; manual Clarity download needed.

### WY (Regular (open))

- **Official county results link:** https://sos.wyo.gov/Elections/Docs/2026/Results/General/2026_General_Statewide_Candidates_Summary.pdf (official PDF by county); Excel zip https://sos.wyo.gov/Elections/Docs/2026/Results/General/2026_Wyoming_General_Results.zip (UNVERIFIED)
- **Format:** PDF + XLSX zip
- **Certified? (date):** YES: State Canvassing Board certified Nov 10 2026
- **Dem/Rep/Total present?:** Yes (R/D/write-in/over/under; total = sum)
- **Registration link + date:** https://sos.wyo.gov/Elections/Docs/VRStats/2026/26SepVR_Stats.pdf (Sep 1 2026, by county and party)
- **Backup source:** OpenElections WY 2026 county file
- **Files in project data folder:** data/2026_senate/WY/ (transcribed from official PDF; sums match); data/national/openelections_2026/
- **Notes:** Hageman (R) ~65% vs Byrd (D) ~35%.
