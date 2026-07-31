/*===========================================================================
  KNHANES 2024  |  Stroke x LF-10
  Re-analysis for BMC Geriatrics submission

  Regenerates every table flagged in the verification audit, plus the
  confidence intervals that Table 3 is currently missing.

  Output: one Excel workbook, one sheet per table.
  Requires: SAS 9.4, SAS/STAT (PROC SURVEYREG / SURVEYMEANS / SURVEYFREQ)
===========================================================================*/

/*---------------------------------------------------------------------------
  0. PATHS

  NOTE ON THE PATH: the folder name contains non-ASCII characters (Korean,
  and the symbols in "★의료정보학" / "☆연구"). SAS on Windows usually copes,
  but if you get "physical file does not exist" or an ERROR on the LIBNAME,
  copy hn24_all.sas7bdat to a plain-ASCII folder such as C:\knhanes\ and
  point ROOT there instead. Do not spend time debugging the path.
---------------------------------------------------------------------------*/

%let root   = C:\Users\imdl2024001\Desktop\정환\★의료정보학\☆연구\호진이 살려내기 프로젝트;
%let outxls = &root.\LF10_rerun_output.xlsx;

libname hn "&root.";

options nofmterr nodate nonumber;


/*---------------------------------------------------------------------------
  1. BUILD THE ANALYTIC DATASET

  The full file is kept and a complete-case indicator (cc) is used with the
  DOMAIN statement, so that stratum/PSU structure is preserved for variance
  estimation. Do NOT subset with a WHERE clause.

  Verified cohort: 6,997 -> age>=65 1,951 -> LF-10 total present 1,715
                   -> covariates complete 1,665  (81 stroke / 1,584 no stroke)
                   -> sequelae 26 none / 18 resolved / 37 persistent
---------------------------------------------------------------------------*/

data an;
  set hn.hn24_all;

  /*--- LF-10 items (no 8/9 codes exist in this cohort; guard anyway) ---*/
  array lf{10} LQ_LF1-LQ_LF10;
  do _i = 1 to 10;
    if lf{_i} in (8,9) then lf{_i} = .;
  end;
  drop _i;

  /*--- Domain scores, rescaled to 0-100 ---*/
  lf_lower  = mean(of LQ_LF1-LQ_LF5) / 4 * 100;
  lf_upper  = mean(LQ_LF6, LQ_LF7)   / 4 * 100;
  lf_adl    = mean(LQ_LF8, LQ_LF9)   / 4 * 100;
  lf_social = LQ_LF10                / 4 * 100;
  lf_total  = LQ_LF_S;

  /*--- Item-level difficulty indicators ("cannot do at all" or "very difficult") ---*/
  array dfc{10} d1-d10;
  do _j = 1 to 10;
    if lf{_j} ne . then dfc{_j} = (lf{_j} <= 1) * 100;
  end;
  drop _j;

  /*--- Item scores rescaled 0-100, for the item-level table ---*/
  array it100{10} i1-i10;
  do _k = 1 to 10;
    if lf{_k} ne . then it100{_k} = lf{_k} / 4 * 100;
  end;
  drop _k;

  /*--- Covariates: 8 = not applicable, 9 = don't know/refused -> missing ---*/
  if edu     in (8,9) then edu_c    = .; else edu_c    = edu;
  if incm    in (8,9) then incm_c   = .; else incm_c   = incm;      /* sex/age-standardised quartile - USED */
  if ho_incm in (8,9) then hoincm_c = .; else hoincm_c = ho_incm;   /* absolute household quartile - sensitivity */
  if DI1_dg  in (8,9) then htn      = .; else htn      = DI1_dg;
  if DE1_dg  in (8,9) then dm       = .; else dm       = DE1_dg;
  if DI2_dg  in (8,9) then dlp      = .; else dlp      = DI2_dg;
  phq = mh_PHQ_S;

  /*--- Age category (age is top-coded at 80) ---*/
  if      65 <= age <= 69 then agec = 1;
  else if 70 <= age <= 74 then agec = 2;
  else if 75 <= age <= 79 then agec = 3;
  else if       age >= 80 then agec = 4;

  /*--- Exposure ---*/
  if      DI3_dg = 1 then stroke = 1;
  else if DI3_dg = 0 then stroke = 0;
  else                    stroke = .;

  /* DI3_2:  1 = persistent sequelae, 2 = resolved, 3 = no sequelae */
  if stroke = 0 then seq = 0;
  else if stroke = 1 then do;
    if      DI3_2 = 3 then seq = 1;   /* stroke, no sequelae   n=26 */
    else if DI3_2 = 2 then seq = 2;   /* resolved              n=18 */
    else if DI3_2 = 1 then seq = 3;   /* persistent            n=37 */
    else                   seq = .;
  end;

  /* Manual dummies: PROC SURVEYREG uses GLM (last-level-reference)
     parameterisation, so explicit dummies keep "no stroke" as the reference. */
  seq_none = (seq = 1);
  seq_resv = (seq = 2);
  seq_pers = (seq = 3);

  /*--- Comorbidities for the sensitivity model  ***CORRECTED LABELS***
        DI4_dg = myocardial infarction OR angina pectoris (combined item)
        DI5_dg = myocardial infarction alone  -> NESTED inside DI4_dg, dropped
        DM4_dg = osteoporosis
        DJ4_dg = ASTHMA  (previously mislabelled as COPD; KNHANES has no
                          self-reported COPD item - only spirometric HE_COPD1) ---*/
  if DI4_dg in (8,9) then mi_ang = .; else mi_ang = DI4_dg;
  if DM4_dg in (8,9) then ost    = .; else ost    = DM4_dg;
  if DJ4_dg in (8,9) then asthma = .; else asthma = DJ4_dg;
  if DI5_dg in (8,9) then mi_only = .; else mi_only = DI5_dg;   /* reported for transparency only */

  /*--- Activity limitation ---*/
  if      LQ4_00 = 1 then actlim = 1;
  else if LQ4_00 = 2 then actlim = 0;
  else                    actlim = .;

  if      LQ4_06 = 1 then reason_stroke = 1;
  else if LQ4_06 = 0 then reason_stroke = 0;
  else                    reason_stroke = .;

  /*--- Time since stroke onset ---*/
  if stroke = 1 and 0 <= DI3_ag <= 80 then onset = age - DI3_ag;
  if onset ne . then do;
    if onset <= 5 then onsetgrp = 1; else onsetgrp = 2;
  end;

  /*--- Complete-case indicator = the analytic cohort ---*/
  cc = ( age >= 65
         and lf_total ne .
         and stroke   ne .
         and agec ne . and sex ne .
         and edu_c ne . and incm_c ne .
         and htn ne . and dm ne . and dlp ne . and phq ne . );

  /*--- Domains for the item-level table ---*/
  if cc = 1 and stroke = 0 then dom_str = 1;
  else if cc = 1 and stroke = 1 then dom_str = 2;
  else dom_str = 0;

  /*--- Domains for subgroup models ---*/
  cc_actlim = (cc = 1 and actlim = 1);
  cc_on1    = (cc = 1 and (stroke = 0 or onsetgrp = 1));
  cc_on2    = (cc = 1 and (stroke = 0 or onsetgrp = 2));
run;

/*--- Sanity check: this MUST print 1665 / 81 / 1584 and 26 / 18 / 37 ---*/
title "CHECK 0 - cohort must be 1665 (81 stroke / 1584 no stroke)";
proc freq data=an;
  where cc = 1;
  tables stroke seq / missing;
run;
title;


/*---------------------------------------------------------------------------
  2. MACRO: survey-weighted linear regression, one outcome at a time
---------------------------------------------------------------------------*/

%macro srun(outcome=, exposure=, covs=, domvar=cc, tag=, incvar=incm_c);
proc surveyreg data=an;
  strata kstrata;
  cluster psu;
  weight wt_itvex;
  domain &domvar.;
  class agec sex edu_c &incvar. htn dm dlp;
  model &outcome. = &exposure. agec sex edu_c &incvar. htn dm dlp phq &covs.
        / solution clparm;
  ods output ParameterEstimates = _pe_&tag._&outcome.;
run;

data _res_&tag._&outcome.;
  set _pe_&tag._&outcome.;
  length Table $24 Outcome $12 Term $16;
  Table   = "&tag.";
  Outcome = "&outcome.";
  Term    = Parameter;
  if &domvar. = 1;
  if Parameter in ('stroke','seq_none','seq_resv','seq_pers');
  keep Table Outcome Term Estimate StdErr LowerCL UpperCL tValue Probt;
run;
%mend srun;

%let COV = ;   /* base covariate set is inside the macro */


/*---------------------------------------------------------------------------
  3. TABLE 2  -  stroke history (binary exposure)
---------------------------------------------------------------------------*/
%srun(outcome=lf_lower , exposure=stroke, tag=Table2);
%srun(outcome=lf_upper , exposure=stroke, tag=Table2);
%srun(outcome=lf_adl   , exposure=stroke, tag=Table2);
%srun(outcome=lf_social, exposure=stroke, tag=Table2);
%srun(outcome=lf_total , exposure=stroke, tag=Table2);

data T2_stroke;
  set _res_Table2_:;
run;


/*---------------------------------------------------------------------------
  4. TABLE 3  -  sequelae stage  ***THE KEY OUTPUT: CI + P***
      reference group = no stroke (n = 1,584)
---------------------------------------------------------------------------*/
%srun(outcome=lf_lower , exposure=seq_none seq_resv seq_pers, tag=Table3);
%srun(outcome=lf_upper , exposure=seq_none seq_resv seq_pers, tag=Table3);
%srun(outcome=lf_adl   , exposure=seq_none seq_resv seq_pers, tag=Table3);
%srun(outcome=lf_social, exposure=seq_none seq_resv seq_pers, tag=Table3);
%srun(outcome=lf_total , exposure=seq_none seq_resv seq_pers, tag=Table3);

data T3_sequelae;
  set _res_Table3_:;
  length Group $22;
  if      Term = 'seq_none' then Group = 'No sequelae (n=26)';
  else if Term = 'seq_resv' then Group = 'Resolved (n=18)';
  else if Term = 'seq_pers' then Group = 'Persistent (n=37)';
run;


/*---------------------------------------------------------------------------
  5. SUPP TABLE 2  -  item-level means and difficulty rates   [REGENERATE]
      The published version does not reproduce and is inconsistent with
      Table 1 (published items 1-5 average to 79.24; Table 1 lower-limb
      domain is 81.27). Replace it with this output.
---------------------------------------------------------------------------*/
proc surveymeans data=an mean stderr;
  strata kstrata;
  cluster psu;
  weight wt_itvex;
  domain dom_str;
  var i1-i10 d1-d10;
  ods output Domain = S2_items_raw;
run;

data S2_items;
  set S2_items_raw;
  where dom_str in (1,2);
  length Group $12 Measure $12;
  if dom_str = 1 then Group = 'No stroke'; else Group = 'Stroke';
  if substr(VarName,1,1) = 'i' then Measure = 'Mean score';
  else Measure = 'Difficulty %';
  keep Group VarName Measure Mean StdErr;
run;


/*---------------------------------------------------------------------------
  6. SUPP TABLE 5A  -  sensitivity analyses
---------------------------------------------------------------------------*/

/* 6a. restricted to participants with activity limitation (n = 377) */
%srun(outcome=lf_total, exposure=stroke, domvar=cc_actlim, tag=S5A_actlim);

/* 6b. additional comorbidity adjustment - CORRECTED variable set
       (mi_ang = MI or angina; ost = osteoporosis; asthma = asthma).
       DI5_dg is nested inside DI4_dg and is therefore NOT included. */
%srun(outcome=lf_total, exposure=stroke, covs=mi_ang ost asthma, tag=S5A_comorb);

/* 6c. income specification sensitivity: absolute household quartile */
%srun(outcome=lf_total, exposure=stroke, incvar=hoincm_c, tag=S5A_hoincm);

/* 6d. time since onset */
%srun(outcome=lf_lower , exposure=stroke, domvar=cc_on1, tag=S4_within5);
%srun(outcome=lf_upper , exposure=stroke, domvar=cc_on1, tag=S4_within5);
%srun(outcome=lf_adl   , exposure=stroke, domvar=cc_on1, tag=S4_within5);
%srun(outcome=lf_social, exposure=stroke, domvar=cc_on1, tag=S4_within5);
%srun(outcome=lf_total , exposure=stroke, domvar=cc_on1, tag=S4_within5);
%srun(outcome=lf_lower , exposure=stroke, domvar=cc_on2, tag=S4_beyond5);
%srun(outcome=lf_upper , exposure=stroke, domvar=cc_on2, tag=S4_beyond5);
%srun(outcome=lf_adl   , exposure=stroke, domvar=cc_on2, tag=S4_beyond5);
%srun(outcome=lf_social, exposure=stroke, domvar=cc_on2, tag=S4_beyond5);
%srun(outcome=lf_total , exposure=stroke, domvar=cc_on2, tag=S4_beyond5);

data S5A_sens;
  set _res_S5A_: ;
run;

data S4_onset;
  set _res_S4_: ;
run;


/*---------------------------------------------------------------------------
  7. SUPP TABLE 5B  -  comorbidity distribution   [CORRECTED LABELS]
---------------------------------------------------------------------------*/
proc surveyfreq data=an;
  where cc = 1;
  strata kstrata;
  cluster psu;
  weight wt_itvex;
  tables stroke * (mi_ang mi_only ost asthma) / row chisq;
  ods output CrossTabs = S5B_comorb;
run;


/*---------------------------------------------------------------------------
  8. SUPP TABLE 5C  -  covariate distribution within the stroke group
      The published version is wrong (age groups sum to 88, education to 82,
      against a group of 81). Recommendation is to DELETE the table, since
      Table 1 already reports these distributions correctly. This output is
      provided only if you decide to keep it.
---------------------------------------------------------------------------*/
proc surveyfreq data=an;
  where cc = 1 and stroke = 1;
  strata kstrata;
  cluster psu;
  weight wt_itvex;
  tables agec sex edu_c incm_c htn dm / cl;
  ods output OneWay = S5C_covdist;
run;


/*---------------------------------------------------------------------------
  9. SUPP TABLE 5D  -  stroke as the reason for activity limitation
      Report COUNTS, not percentages: two cells contain exactly one event.
---------------------------------------------------------------------------*/
proc freq data=an;
  where cc = 1 and stroke = 1;
  tables seq * reason_stroke / norow nocol nopercent missing;
  ods output CrossTabFreqs = S5D_reason;
run;


/*---------------------------------------------------------------------------
 10. SUPP TABLE 1  -  the missingness problem
      Among the 286 excluded participants, DI3_dg is coded 9 (don't know /
      no response) for 212. The published 9.2% is 8/74 on an available-case
      basis. This cross-tab documents that explicitly.
---------------------------------------------------------------------------*/
proc freq data=an;
  where age >= 65;
  tables cc * DI3_dg / missing norow nocol nopercent;
  ods output CrossTabFreqs = S1_missing;
run;

proc surveymeans data=an mean stderr;
  strata kstrata;
  cluster psu;
  weight wt_itvex;
  domain cc;
  var age sex;
  ods output Domain = S1_agesex;
run;


/*---------------------------------------------------------------------------
 11. EXPORT
---------------------------------------------------------------------------*/
ods excel file="&outxls."
    options(sheet_interval='none' embedded_titles='yes');

%macro sheet(ds, name);
  ods excel options(sheet_name="&name.");
  title "&name.";
  proc print data=&ds. noobs; run;
  title;
%mend sheet;

%sheet(T3_sequelae , T3_sequelae);     /* <- the one that matters most */
%sheet(T2_stroke   , T2_stroke);
%sheet(S2_items    , S2_items);
%sheet(S5A_sens    , S5A_sensitivity);
%sheet(S4_onset    , S4_onset);
%sheet(S5B_comorb  , S5B_comorbidity);
%sheet(S5C_covdist , S5C_covdist);
%sheet(S5D_reason  , S5D_reason);
%sheet(S1_missing  , S1_missing);
%sheet(S1_agesex   , S1_agesex);

ods excel close;

/*--- CSV fallback, in case ODS EXCEL is unavailable in your SAS licence ---*/
%macro tocsv(ds);
  proc export data=&ds. outfile="&root.\csv_&ds..csv" dbms=csv replace; run;
%mend tocsv;
/*
%tocsv(T3_sequelae); %tocsv(T2_stroke);   %tocsv(S2_items);
%tocsv(S5A_sens);    %tocsv(S4_onset);    %tocsv(S5B_comorb);
%tocsv(S5C_covdist); %tocsv(S5D_reason);  %tocsv(S1_missing); %tocsv(S1_agesex);
*/

/*===========================================================================
  EXPECTED VALUES  -  if these do not match, stop and tell me

  CHECK 0        cc=1 -> 1665;  stroke 81 / 1584;  seq 0=1584 1=26 2=18 3=37
  T2_stroke      lf_lower -6.29 | lf_upper -7.01 | lf_adl -5.09
                 lf_social -5.29 | lf_total -6.09
  T3_sequelae    persistent: lower -8.00, upper -10.15, adl -9.84,
                 social -11.68, total -9.17
                 resolved:   lower -6.27, upper -9.12, adl +5.23,
                 social +1.79, total -3.74
                 no sequelae: lower -3.70, upper -0.41, adl -6.69,
                 social -1.60, total -3.43
  S5A_actlim     -5.91   (n = 377)
  S5A_comorb     approx -5.6  (differs from the published -5.44 because the
                               nested MI variable has been removed)
  S5A_hoincm     approx -6.46
  S4_within5     adl -8.89 | total -4.29        (n = 40)
  S4_beyond5     lower -9.21 | upper -10.40 | total -7.62   (n = 41)
  S2_items       no-stroke items 1-5 must average to 81.27 (= Table 1)
                 expected: 86.6, 83.4, 67.8, 87.0, 81.5
  S1_missing     cc=0 row:  DI3_dg 0 = 66,  1 = 8,  9 = 212   (total 286)
===========================================================================*/
