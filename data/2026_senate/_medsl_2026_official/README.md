# 2026-elections-official

This is the MIT Election Data + Science Lab repository for precinct-level election returns from the 2026 General Election in the United States.

If you notice any issues in our results, please open an issue in this repository. **We ask that you triple check that potential issues exist in the repository's data and are not an artifact of the way that you are processing the data.**

## Contributors

These data are the culmination of a multi-year effort by a team of MEDSL research staff as well as MIT graduate and undergraduate students. Contributors to the 2026 release will be listed here. We thank the following people for their contributions to the 2026 release: Charles Stewart III, Honor Durham, Mason Reece, Rachel Wright. We also thank Arianna Conte, Claire DeSoi, Sean Greene, and Jason Rhode for their support as MEDSL staff.

## Usage
### Methods and accuracy
For any questions about how we clean and Quality Assure these data, and how accurate they are, please consult this paper, which answers those questions for our 2016, 2018, and 2020 precinct data efforts (see Appendix E for precinct data processing methods): https://arxiv.org/abs/2106.04570

For more of our election return data, visit [our website](https://electionlab.mit.edu/data) or the [Harvard Dataverse](https://dataverse.harvard.edu/dataverse/medsl_election_returns).

We strongly encourage a careful reading of the below and our [codebook](codebook.md) before you begin working with the data.

### Warnings
* In general, users need to exercise real caution when computing descriptive statistics. Please make sure you understand exactly which rows belong in the computation you're performing. Here are two of the most common pitfalls:
   * Sometimes the way that states report data generates fictitious zero-vote rows, where a candidate is recorded as getting no votes in a precinct where they did not actually appear on the ballot. It is important to ensure that these rows do not contaminate, for example, the mean vote share for a candidate.
   * We typically retain exactly the modes that states report. This can lead to double-counting if users do not select the correct modes, for example if modes are split apart *and* a mode value of `TOTAL` exists.
* While we attempt to verify every value of every variable, `magnitude` values in particular may be approximate for local-level offices. Please double-check these values before relying on them. We are working on quality assuring these values.
* `mode` values typically retain the state's original classification. These original data sources may not identify modes in a way that is consistent across jurisdictions, and one jurisdiction may report both `MAIL` and `ABSENTEE`, for example.
* In some small jurisdictions in California, Kansas, Nevada, and New Mexico, vote counts are not published due to privacy concerns. In these cases `votes = "*"`.

## State-specific information
### Alabama
*Added:*  
*Source:*  

### Alaska
*Added:*  
*Source:*  

### Arizona
*Added:*  
*Source:*  

### Arkansas
*Added:*  
*Source:*  

### California
*Added:*  
*Source:*  

### Colorado
*Added:*  
*Source:*  

### Connecticut
*Added:*  
*Source:*  

### Delaware
*Added:* 2026-12-01  
*Source:* [Delaware Department of Elections](https://elections.delaware.gov/results/enr/GE2026.html?group=Election+District&filter=)

### District of Columbia
*Added:*  
*Source:*  

### Florida
*Added:*  
*Source:*  

### Georgia
*Added:*  
*Source:*  

### Hawaii
*Added:*  
*Source:*  

### Idaho
*Added:*  2026-12-02  
*Source:*  [Idaho Secretary of State](https://results.voteidaho.gov/results/public/id/elections/nov2026)

### Illinois
*Added:*  
*Source:*  

### Indiana
*Added:*  
*Source:*  

### Iowa
*Added:*  
*Source:*  

### Kansas
*Added:*  
*Source:*  

### Kentucky
*Added:*  
*Source:*  

### Louisiana
*Added:*  2026-12-03  
*Source:*  [Louisiana Secretary of State](https://voterportal.sos.la.gov/graphical)

### Maine
*Added:*  
*Source:*  

### Maryland
*Added:*  
*Source:*  

### Massachusetts
*Added:*  
*Source:*  

### Michigan
*Added:*  
*Source:*  

### Minnesota
*Added:*  
*Source:*  

### Mississippi
*Added:*  
*Source:*  

### Missouri
*Added:*  
*Source:*  

### Montana
*Added:*  
*Source:*  

### Nebraska
*Added:*  
*Source:*  

### Nevada
*Added:*  
*Source:*  

### New Hampshire
*Added:*  
*Source:*  

### New Jersey
*Added:*  
*Source:*  

### New Mexico
*Added:*  
*Source:*  

### New York
*Added:*  
*Source:*  

### North Carolina
*Added:*  
*Source:*  

### North Dakota
*Added:*  
*Source:*  

### Ohio
*Added:*  
*Source:*  

### Oklahoma
*Added:*  2026-12-01  
*Source:*  [Oklahoma State Election Board](https://results.okelections.gov/OKER/?elecDate=20261103)

### Oregon
*Added:*  
*Source:*  

### Pennsylvania
*Added:*  
*Source:*  

### Rhode Island
*Added:*  
*Source:*  

### South Carolina
*Added:*  2026-12-03   
*Source:*  [South Carolina State Election Commission](https://www.enr-scvotes.org/SC/127300/web.345435/#/summary)

### South Dakota
*Added:*  
*Source:*  

### Tennessee
*Added:*  
*Source:*  

### Texas
*Added:*  
*Source:*  

### Utah
*Added:*  
*Source:*  

### Vermont
*Added:* 2026-12-01   
*Source:* [Vermont Secretary of States](https://electionresults.vermont.gov/)

### Virginia
*Added:*  
*Source:*  

### Washington
*Added:*  
*Source:*  

### West Virginia
*Added:*  
*Source:*  

### Wisconsin
*Added:*  
*Source:*  

### Wyoming
*Added:*  2026-12-01  
*Source:* [Wyoming Secretary of State](https://sos.wyo.gov/Elections/Docs/2026/2026GeneralResults.aspx)

---

All sections without current entries are placeholders and will be updated as additional states are processed.
