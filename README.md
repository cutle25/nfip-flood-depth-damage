# Flood depth-damage curves for elevated and non-elevated homes (FEMA NFIP claims, SQLite + Excel)

This project models depth-damage curves, mapping flood water depth to the ACV damage ratio (building damage ÷ building property value), for insured single-family homes in FEMA's NFIP Redacted Claims (v3). It covers claims with a recorded, nonzero water depth. The data contains only claims: policies that never had a claim are not in it, so the curves describe damage severity given a claim, not expected losses. The main investigation compares elevated and non-elevated homes at the same water depth above the floor. That shows how damage differs once water is inside the home, not the full benefit of elevating, which is mostly that water reaches the floor less often. The comparison is checked within flood type, era (pre-2021 / 2021+) and state, and a 4-parameter logistic curve is fitted to the binned medians.

**Main finding:** from 2 to 15 ft, elevated homes have a lower median damage ratio than non-elevated homes in all 9 depth bins with enough claims to compare (2–3 ft: 0.298 non-elevated vs 0.144 elevated). The direction holds within tidal, riverine and rainfall claims and before 2021, but the size of the gap differs: at middle depths it comes mostly from tidal claims, and New Jersey goes the other way at 3–7 ft.

## Questions
1. How does the median damage ratio change with water depth?
2. At the same depth above the floor, do elevated and non-elevated homes have different damage ratios?
3. Does that difference hold within flood type, era and state, or is it a mix effect?

## Data
[NFIP Redacted Claims v3](https://www.fema.gov/openfema-data-page/nfip-redacted-claims-v3) from OpenFEMA, downloaded 2026-11-22 as `NfipClaimsV3.csv` (2,731,064 rows, about 1.1 GB). The file is not in this repo; download it from the link and import it into the raw table created by `sql/00_create_raw_table.sql`.

| Field | Use |
|---|---|
| `waterDepth` | Depth in inches. The dictionary says some values were recorded in feet and gives no reference point |
| `buildingDamageAmount`, `buildingPropertyValue` | Both actual cash value (ACV). Damage ratio = damage × 1.0 ÷ value |
| `elevatedBuildingIndicator` | '1' elevated, '0' non-elevated; the only fully populated elevation field |
| `causeOfDamage` | Flood type for the checks: tidal (1), riverine (2), rainfall accumulation (4), other |
| `yearOfLoss`, `state` | Era and state checks |
| `occupancyType`, `numberOfFloorsInTheInsuredBuilding` | Scope: single-family homes, no mobile homes |

**Assumption:** depth is measured from the lowest floor. This is not documented. It is consistent with negative depths existing and with the negative share being the same (5.2%) for elevated and non-elevated homes. Every comparison in this README depends on it.

## Cleaning
Raw data is never changed; each step is a view in `sql/02_pipeline.sql`, and every rule has an entry in the issues log.

| Step | Rows after |
|---|---|
| Raw table | 2,731,064 |
| Cast to numeric types | 2,731,064 |
| Integrity and scope: id present and unique, date matches year; single-family, not mobile home; property value > 0; damage present; flood causes only | 1,718,238 |
| Validity: depth recorded and nonzero, ≤ 360 in, not 99; value < $5M; damage ≤ value; TX 2017 cluster | **1,104,763** |

The issues that matter most (full log: `issues_log.md`):

| Issue | Size | Treatment |
|---|---|---|
| Depth missing or zero (zero behaves like missing) | 603,358 rows | Excluded |
| Depth = 99 in, a placeholder code | 7,562 rows | Excluded |
| Property values near $2.1B (32-bit integer limit) | 4,727 rows ≥ $5M | Excluded |
| Damage greater than property value | 1,594 rows | Excluded |
| Inches and feet mixed below 1 ft | 880,833 rows (0–1 ft bin) | Kept and flagged; that bin is not interpreted |

## Method
1. **Bins:** below floor (negative depths), whole-foot bins 0–1 ft to 19–20 ft (left-closed, because depth heaps at whole feet), and 20+ ft.
2. **Summary per bin:** n, median damage ratio with a 95% confidence interval (order-statistic method), and the p25–p75 band. The median, because the ratio is skewed with a pile-up at 1.0.
3. **Read rule for comparisons, fixed in advance:** bins 2–15 ft only; at least 100 claims in each group; the two CIs do not overlap.
4. **Checks:** the comparison is repeated within flood type (tidal, riverine, rainfall; "other" is reported but not interpreted), era (pre-2021 / 2021+) and state (NC, TX, LA, NJ and all other states, chosen because their share differs most between the groups). One stratifier at a time; strata are not crossed.
5. **Curve fit:** a 4-parameter logistic (floor, ceiling, midpoint, steepness) fitted to the binned medians from 2–3 ft through 20+ ft, with x = mean depth in the bin and weights 1 / SE², in Excel Solver (GRG Nonlinear) with a restart check. Three fits: all claims, non-elevated, elevated.

## Results

### All claims
![Median damage ratio by depth, all claims](images/pooled_curve.png)

The median damage ratio is a flat band of 0.24–0.30 from 1 to 8 ft. The bins differ by more than sampling noise but without a trend, so the differences are not interpreted. Between 8 and 11 ft it steps up (0.273 → 0.516 → 0.620 → 0.841), and above 11 ft it stays between 0.83 and 1.00. Inside every bin claims vary widely: at 6–7 ft the middle half of claims runs from 0.085 to 0.691. Table: `results/pooled_bins.csv`.

### Elevated vs non-elevated
![Median damage ratio by depth, non-elevated vs elevated](images/elevated_vs_non_elevated.png)

From 2 to 15 ft, 9 bins meet the read rule, and in all 9 the elevated median is lower. At 6–7 ft, the median ratio is 0.252 for non-elevated homes (95% CI 0.236–0.269, n = 4,271) and 0.189 for elevated homes (95% CI 0.170–0.213, n = 1,618); the CIs do not overlap, and the elevated median is lower. This 6–7 ft gap comes mostly from tidal claims; rainfall and riverine claims show no clear gap at that depth (see Checks).

42.3% of non-elevated claims are accumulation of rainfall or snowmelt, compared with 27.5% of elevated claims, so the comparison was repeated within each flood type.

Because depth is assumed to be measured from the floor, this compares damage once water is at the same height above the floor. It does not measure the effect of elevating a given home, and the main benefit of elevating, water reaching the floor less often, is a claim-frequency effect that claims data can't show. Table: `results/bins_by_group.csv`.

### Checks: flood type, era, state
Readable bins out of 13 (2–15 ft) in each stratum, using the read rule above:

| Check | Stratum | Elevated lower | Elevated higher | Not readable |
|---|---|---|---|---|
| Flood type | tidal | 10 | 0 | 3 |
| | rainfall | 4 | 0 | 9 |
| | riverine | 4 | 0 | 9 |
| | other (not interpreted) | 0 | 0 | 13 |
| Era | pre-2021 | 9 | 0 | 4 |
| | 2021+ | 0 | 0 | 13 |
| State | Louisiana | 8 | 0 | 5 |
| | Texas | 7 | 0 | 6 |
| | North Carolina | 2 | 0 | 11 |
| | New Jersey | 0 | 4 | 9 |
| | all other states | 5 | 0 | 8 |

**Flood type.** Within each flood type, the elevated median is below the non-elevated median in 10 of 10 interpretable bins between 2–15 ft for tidal claims, 4 of 4 for rainfall claims, and 4 of 4 for riverine claims, and above it in none, so the gap is not explained by the difference in flood-cause mix. The gap is largest for tidal claims (9–10 ft: 0.929 non-elevated vs 0.420 elevated) and is close to zero for rainfall claims at 6–9 ft and riverine claims at 4–9 ft, where both groups have at least 100 claims but the CIs overlap, so it is reported per flood type rather than as one number. Above 9 ft for rainfall and 11 ft for riverine, there are too few claims to read. At 9–10 ft for tidal claims, the median ratio is 0.929 for non-elevated claims (95% CI 0.881–0.964, n = 211) and 0.420 for elevated claims (95% CI 0.270–0.588, n = 138); the CIs do not overlap.

For "other" flood-cause claims (n = 46,648 non-elevated and 12,470 elevated), the stratum is reported rather than interpreted because it was excluded from interpretation in advance; 12 of 13 bins in 2–15 ft have fewer than 100 claims in at least one group, and the remaining bin's CIs overlap.

**Era.** Restricted to pre-2021 claims (n = 1,022,259: 820,344 non-elevated and 201,915 elevated), the negative elevation gap persists: 9 of 9 interpretable bins between 2–15 ft show lower medians for elevated claims, matching the 9 interpretable bins in the main analysis. At 9–10 ft for pre-2021 claims, the median ratio is 0.723 for non-elevated claims (95% CI 0.659–0.780, n = 629) and 0.404 for elevated claims (95% CI 0.337–0.474, n = 327); the CIs do not overlap. For 2021+ claims (n = 82,504: 68,708 non-elevated and 13,796 elevated), no bins between 2–15 ft have at least 100 claims in both groups; all 7 bins with claims in both groups show a lower elevated median, but the data can't confirm the gap there.

**State.** Within each state where the negative gap persists, the elevated median is below the non-elevated median in 8 of 8 interpretable bins between 2–15 ft for Louisiana, 7 of 7 for Texas, and 5 of 5 for all other states, and above it in none, so the gap is not explained by the difference in state mix in these three strata. The gap is largest among bins that can be read for Texas claims (5–6 ft: 0.591 non-elevated vs 0.079 elevated) and flips direction for New Jersey claims (4 of 4 interpretable bins between 2–15 ft show higher medians for elevated claims, e.g., 5–6 ft: 0.114 non-elevated vs 0.204 elevated), so it is reported per state rather than as one number. At 5–6 ft for Texas claims, the median ratio is 0.591 for non-elevated claims (95% CI 0.558–0.643, n = 385) and 0.079 for elevated claims (95% CI 0.063–0.097, n = 371); at 5–6 ft for New Jersey claims, it is 0.114 for non-elevated claims (95% CI 0.104–0.128, n = 717) and 0.204 for elevated claims (95% CI 0.159–0.258, n = 215); in both, the CIs do not overlap.

New Jersey's flood-cause composition differs substantially by elevation status (tidal: 42.9% non-elevated vs 61.6% elevated; riverine: 28.6% non-elevated vs 13.1% elevated), providing a partial explanation for the state-level flip, but not a confirmed one, because state and flood type were not crossed (decided in advance).

For North Carolina, only 2 bins between 2–15 ft (2–3 and 3–4 ft) have at least 100 claims in both groups; in these two readable bins, the elevated median is lower. Up to 9 ft, all bins but 7–8 ft (+0.092) show lower elevated medians. From 9 ft up, each bin has fewer than 25 claims per group, and 3 of the 4 bins with both groups are positive, so the data can't confirm the gap there.

Because flood-cause composition varies sharply across states, a state stratum is partly a flood-type stratum rather than a purely geographic contrast.


Table: `results/stratified_checks.csv`.

### Fitted curves
![Fitted curves, non-elevated vs elevated](images/fitted_curves.png)

Fitted to the median damage ratios for claims with 2 ft of water or more (weighted by each median's precision), the curve for all claims rises from a floor of 0.260 to a ceiling of 0.995, reaching halfway at 9.1 ft. Most of the rise happens between 7.5 and 10.7 ft.

The curve summarizes bin medians, not individual claims: in the 6–7 ft bin, the middle half of claims runs from 0.085 to 0.691, far wider than the curve's largest miss (0.157 at 13–14 ft). The curve also misses the observed pattern in two different ways: from 2–9 ft, it misses in both directions, smoothing over fluctuations in the bin medians (5 bins miss by more than 2 standard errors); from 11–20 ft, all 9 bin medians fall below the curve (7 miss by more than 2 standard errors), so the fit is too high in this range. The curve is not read below 2 ft.

Fitted the same way, the non-elevated curve has a floor of 0.303 and reaches halfway at 8.9 ft, while the elevated curve has a floor of 0.142 and reaches halfway at 10.0 ft. Both curves pool flood types, so the gap at middle depths comes mostly from tidal claims (see Checks). Because the fit provides no uncertainty estimates for its parameters, the 1.1 ft midpoint shift and the lower steepness of the elevated curve (0.67 vs 1.68) are not interpreted. Table: `results/fitted_curves.csv`.

## What the results mean, and don't
- **Severity, not expected loss.** The curves say how bad damage is when a claim happens at a given depth. Expected loss also needs how often water reaches a home and how many homes are insured, which this data doesn't have.
- **Not the effect of elevating a home.** Elevated and non-elevated homes differ in more than elevation: flood type, state and value (median property value $130,627 vs $105,173). The checks show the lower elevated ratio is not explained by flood-type or era mix alone, but other differences are untested.

## Limitations
- **Depth reference is assumed.** If depth is measured from the ground instead of the floor, the elevated vs non-elevated comparison means something different.
- **Mixed units below 1 ft.** Some depths were recorded in feet, which can't be identified row by row. The 0–1 ft bin (880,833 claims, 80% of the data) is not interpreted, and 1–2 ft is a smaller edge case; results are read from 2 ft up.
- **Zero-depth exclusion.** 603,358 claims with missing or zero depth are excluded. They have much lower ratios, so the curves describe recorded-depth claims, which are more severe and lean toward tidal and riverine floods.
- **Curve fit.** The symmetric S-curve sits above the medians at 11–20 ft. The elevated band also drifts up from 0.14 to 0.24 over 2–8 ft, so its low steepness and later midpoint partly absorb a band that isn't flat; deep elevated bins are thin.
- **2021+ claims.** Only 82,504 claims, too few for any readable bin; non-elevated medians at 2–5 ft are higher than before 2021 (0.43–0.51 vs 0.29–0.34).
- **State and flood type are tangled** (states differ in which flood types they get) and were not crossed. The New Jersey reversal may partly reflect its flood-type mix, which was not tested.
- **State code 'UN'** (7,476 claims, almost all non-elevated) is included in "all other states".
- **Dropped fields:** foundation type and basement type were too sparse or inconsistently coded, so their effects are not analyzed.

## How this was made
- This was a learning project, my second database project, done with an AI assistant (Claude) as tutor and reviewer.
- I chose the question, ran the profiling and decided the cleaning rules. The assistant reviewed each decision and pushed back where the evidence didn't support it.
- In `01_profiling.sql` and `02_pipeline.sql`, I decided what to check, what each result meant and which rule or next query followed; the queries are built from techniques in a SQL reference the assistant wrote as it taught them. `03_modeling.sql` follows fill-in templates the assistant wrote for each modeling method; I set up the shared definitions (Task 0) and filled in the rest. The assistant reviewed every query, and I revised. It also wrote `00_create_raw_table.sql`.
- The modeling methods were new to me. The assistant proposed most of the modeling design choices (the read rule, the curve's form and weights); I confirmed or changed them, and I chose the era and state checks and the state strata.
- I ran the analysis and wrote the result sentences, revising them over several rounds of review. The assistant did most of the drafting of this README, using the numbers from our work, and redrew the charts from my Excel result tables.

## How to run
Requires SQLite 3.25 or later (window functions). I used DBeaver; note that in DBeaver a blank line inside a statement splits it.

| Script | What it does |
|---|---|
| `sql/00_create_raw_table.sql` | Creates `nfip_claims_raw` (all TEXT); then import `NfipClaimsV3.csv` into it |
| `sql/01_profiling.sql` | Investigation behind each issue in the log (counts as trailing comments) |
| `sql/02_pipeline.sql` | Cleaning views in order, funnel counts, creates `calculation_values` (1,104,763 rows) |
| `sql/03_modeling.sql` | Bins, medians and CIs, group comparison, mix checks, stratified checks, curve-fit inputs |

The curve fit itself was run in Excel Solver on the output of `03_modeling.sql` Task 6a; the fitted parameters are in `results/fitted_curves.csv`.

## Repo layout
```
README.md
issues_log.md
sql/        00–03 scripts
results/    pooled_bins.csv, bins_by_group.csv, stratified_checks.csv, fitted_curves.csv
images/     pooled_curve.png, elevated_vs_non_elevated.png, fitted_curves.png
```
