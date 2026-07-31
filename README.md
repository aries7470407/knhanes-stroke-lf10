# Stroke sequelae status and functional impairment in community-dwelling older adults

Analysis code for a nationally representative cross-sectional study of the
2024 Korea National Health and Nutrition Examination Survey (KNHANES).

## What this repository contains

| File | Description |
|---|---|
| `analysis.sas` | Complete SAS 9.4 program: cohort construction, all main and supplementary analyses, export to Excel |
| `README.md` | This file |

## Data

The analysis uses **publicly available** KNHANES raw data. The data are **not**
redistributed here; they must be downloaded directly from the Korea Disease
Control and Prevention Agency.

1. Go to <https://knhanes.kdca.go.kr>
2. Register and accept the data-use agreement
3. Download the 2024 file (ninth cycle, third year): `hn24_all.sas7bdat`
4. Place it in a folder and point the `root` macro variable in `analysis.sas` to it

No identifiable information is contained in the file; it is distributed fully
anonymised and top-coded (ages of 80 years and above are collapsed).

## Requirements

- SAS 9.4 or later with SAS/STAT (`PROC SURVEYREG`, `PROC SURVEYMEANS`, `PROC SURVEYFREQ`)
- No additional packages

## How to run

```sas
%let root   = <folder containing hn24_all.sas7bdat>;
%let outxls = &root.\LF10_rerun_output.xlsx;
```

Set those two macro variables at the top of `analysis.sas`, then submit the
whole program. It writes one Excel workbook with a sheet per table.

## Analytic cohort

```
6,997  all KNHANES 2024 participants
1,951  aged >= 65 years
1,715  with a valid LF-10 total score      (236 excluded)
1,665  complete covariate data             ( 50 excluded)   <- analytic cohort
         81  history of stroke
       1,584  no history of stroke
Sequelae stage among the 81:  none 26 | resolved 18 | persistent 37
```

The program prints this breakdown as `CHECK 0`. If your numbers differ, stop
and check the input file before interpreting anything downstream.

## Expected output

Key values the program should reproduce (survey-weighted linear regression,
adjusted for age category, sex, education, income quartile, hypertension,
diabetes, dyslipidaemia and PHQ-9 score):

| Outcome | Stroke history (Table 2) | Persistent sequelae vs no stroke (Table 3) |
|---|---|---|
| LF-10 total | -6.09 (-9.97, -2.22) | -9.17 (-14.79, -3.54) |
| Lower limb  | -6.29 (-11.00, -1.59) | -8.00 (-14.25, -1.75) |
| Upper limb  | -7.01 (-11.77, -2.25) | -10.15 (-17.13, -3.17) |
| ADL         | -5.09 (-9.85, -0.33) | -9.84 (-17.39, -2.29) |
| Social participation | -5.29 (-11.12, 0.55) | -11.68 (-21.03, -2.33) |

A full list of expected values is given in the comment block at the end of
`analysis.sas`.

## Notes on variable definitions

- **Income quartile** uses the KNHANES `incm` variable: quartiles of monthly
  equivalised household income (household income divided by the square root of
  household size) computed **within sex and five-year age strata**. It indexes
  relative economic position among same-sex, same-age peers, not absolute
  household income. A sensitivity analysis using the absolute household
  quartile (`ho_incm`) is included.
- **Comorbidity sensitivity model** adjusts for `DI4_dg` (myocardial infarction
  *or* angina pectoris, a single combined KNHANES item), `DM4_dg`
  (osteoporosis) and `DJ4_dg` (asthma). `DI5_dg` (myocardial infarction alone)
  is nested within `DI4_dg` and is therefore reported descriptively but not
  entered into the model. KNHANES has no self-reported item for COPD.
- **LF-10 domains** are a content-based grouping assigned by the authors; no
  official domain structure has been published.

## Licence

Code released under the MIT Licence. The KNHANES data are governed by the
Korea Disease Control and Prevention Agency's own terms of use.

## Citation

If you use this code, please cite the paper. Full citation will be added on
publication.
