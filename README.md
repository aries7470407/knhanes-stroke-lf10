# Stroke sequelae status and functional impairment in community-dwelling older adults

Analysis code for a cross-sectional study of the 2024 Korea National Health and
Nutrition Examination Survey (KNHANES), examining how functional burden on the
Life Functioning Scale-10 (LF-10) is distributed across stroke sequelae stages
among adults aged 65 years or older.

## What this repository contains

| File | Description |
|---|---|
| `01_main_analysis.sas` | Cohort construction, Tables 1-3, Figures 2-3, Supplementary Tables 1-6 |
| `02_overlap_and_instrument.sas` | Analyses of conceptual overlap ... |
| `KNHANES2024_Stroke_LF10_Supplementary_EN.pdf` | Supplementary Tables 1-6 accompanying the article |
| `README.md` | This file |

Each program rebuilds the analytic dataset itself, so they can be run
independently and in either order. Figures in the published article were
drawn from the estimates these programs export; the numbers, not the plotting
code, are what the programs reproduce.

## Data

The analysis uses **publicly available** KNHANES raw data. The data are **not**
redistributed here; they must be downloaded directly from the Korea Disease
Control and Prevention Agency.

1. Go to <https://knhanes.kdca.go.kr>
2. Register and accept the data-use agreement
3. Download the 2024 file (ninth cycle, third year): `hn24_all.sas7bdat`
4. Place it in a folder and point the `root` macro variable at the top of each
   program to that folder

No identifiable information is contained in the file; it is distributed fully
anonymized and top-coded (ages of 80 years and above are collapsed).

## Requirements

- SAS 9.4 or later with SAS/STAT (`PROC SURVEYREG`, `PROC SURVEYMEANS`,
  `PROC SURVEYFREQ`, `PROC CORR`)
- No additional packages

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

Each program prints this breakdown as a CHECK step. If your numbers differ,
stop and verify the input file before interpreting anything downstream.

## Expected output

Survey-weighted linear regression, adjusted for age category, sex, education,
income quartile, hypertension, diabetes, dyslipidemia and PHQ-9 score.

**Table 2 - stroke history as a binary exposure**

| Outcome | beta (95% CI) |
|---|---|
| LF-10 total | -6.09 (-9.97, -2.22) |
| Lower limb  | -6.29 (-11.00, -1.59) |
| Upper limb  | -7.01 (-11.77, -2.25) |
| ADL         | -5.09 (-9.85, -0.33) |
| Social participation | -5.29 (-11.12, 0.55) |

**Table 3 - persistent sequelae vs no stroke**

| Outcome | beta (95% CI) |
|---|---|
| LF-10 total | -9.17 (-14.79, -3.54) |
| Lower limb  | -8.00 (-14.25, -1.75) |
| Upper limb  | -10.15 (-17.13, -3.17) |
| ADL         | -9.84 (-17.39, -2.29) |
| Social participation | -11.68 (-21.03, -2.33) |

**Overlap analyses (Supplementary Table 3C)**

| Model | n (persistent) | beta (95% CI) |
|---|---|---|
| Persistent sequelae vs no stroke | 37 | -9.01 (-14.60, -3.42) |
| + adjusted for any activity limitation | 37 | -6.78 (-12.42, -1.13) |
| Excluding those naming stroke as the reason | 25 | -4.04 (-10.80, 2.72) |

Weighted prevalence of stroke history: **4.61%**.
A full list of expected values is given in the comment block at the end of each
program.

## Notes on variable definitions

- **Income quartile** uses the KNHANES `incm` variable: quartiles of monthly
  equivalized household income (household income divided by the square root of
  household size) computed **within sex and five-year age strata**. It indexes
  relative economic position among same-sex, same-age peers, not absolute
  household income. A sensitivity analysis using the absolute household
  quartile (`ho_incm`) is included.
- **Sequelae stage** uses `DI3_2`, introduced in the 2024 cycle:
  1 = persistent, 2 = resolved, 3 = no sequelae. Combined with `DI3_dg`
  (physician-diagnosed stroke) this yields the four-level exposure.
- **LF-10 domains** are a content-based grouping assigned by the authors; no
  official domain structure has been published. The social participation
  domain rests on a single item (`LQ_LF10`).
- **Comorbidity sensitivity model** adjusts for `DI4_dg` (myocardial infarction
  *or* angina pectoris, a single combined KNHANES item), `DM4_dg`
  (osteoporosis) and `DJ4_dg` (asthma). `DI5_dg` (myocardial infarction alone)
  is nested within `DI4_dg` and is therefore reported descriptively but not
  entered into the model. KNHANES has no self-reported item for COPD.
- **Activity limitation** uses `LQ4_00`; the reason for activity limitation
  uses `LQ4_06` (stroke named as the reason). One participant did not answer
  `LQ4_00`, so models adjusting for it use 1,664 of the 1,665 participants.

## Licence

Code released under the MIT Licence. The KNHANES data are governed by the
Korea Disease Control and Prevention Agency's own terms of use.

## Citation

If you use this code, please cite the paper. Full citation will be added on
publication.
