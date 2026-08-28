/*===========================================================================
  KNHANES 2024 | Stroke x LF-10
  ADDENDUM for the Epidemiology and Health resubmission

  Adds two blocks that are NOT in the earlier program:
    (A) Conceptual-overlap analyses answering reviewer comment #4
    (B) LF-10 distributional properties (first application of the instrument)

  Run the original knhanes_stroke_lf10_rerun.sas FIRST, or simply run the
  DATA step below, which is identical to the one in that program.

  Output: one Excel workbook, one sheet per block.
===========================================================================*/

%let root   = C:\Users\imdl2024001\Desktop\정환\★의료정보학\☆연구\호진이 살려내기 프로젝트;
%let outxls = &root.\LF10_addendum_output.xlsx;

libname hn "&root.";
options nofmterr nodate nonumber;


/*---------------------------------------------------------------------------
  1. ANALYTIC DATASET  (identical to the main program)
---------------------------------------------------------------------------*/
data an;
  set hn.hn24_all;

  array lf{10} LQ_LF1-LQ_LF10;
  do _i = 1 to 10;
    if lf{_i} in (8,9) then lf{_i} = .;
  end;
  drop _i;

  lf_lower  = mean(of LQ_LF1-LQ_LF5) / 4 * 100;
  lf_upper  = mean(LQ_LF6, LQ_LF7)   / 4 * 100;
  lf_adl    = mean(LQ_LF8, LQ_LF9)   / 4 * 100;
  lf_social = LQ_LF10                / 4 * 100;
  lf_total  = LQ_LF_S;

  /* raw item sum, for the ceiling-effect calculation (max = 40) */
  lf_sum = sum(of LQ_LF1-LQ_LF10);

  if edu     in (8,9) then edu_c    = .; else edu_c    = edu;
  if incm    in (8,9) then incm_c   = .; else incm_c   = incm;
  if DI1_dg  in (8,9) then htn      = .; else htn      = DI1_dg;
  if DE1_dg  in (8,9) then dm       = .; else dm       = DE1_dg;
  if DI2_dg  in (8,9) then dlp      = .; else dlp      = DI2_dg;
  phq = mh_PHQ_S;

  if      65 <= age <= 69 then agec = 1;
  else if 70 <= age <= 74 then agec = 2;
  else if 75 <= age <= 79 then agec = 3;
  else if       age >= 80 then agec = 4;

  if      DI3_dg = 1 then stroke = 1;
  else if DI3_dg = 0 then stroke = 0;
  else                    stroke = .;

  /* DI3_2: 1 = persistent, 2 = resolved, 3 = no sequelae */
  if stroke = 0 then seq = 0;
  else if stroke = 1 then do;
    if      DI3_2 = 3 then seq = 1;
    else if DI3_2 = 2 then seq = 2;
    else if DI3_2 = 1 then seq = 3;
    else                   seq = .;
  end;
  seq_none = (seq = 1);
  seq_resv = (seq = 2);
  seq_pers = (seq = 3);

  /* activity limitation and its reason */
  if      LQ4_00 = 1 then actlim = 1;
  else if LQ4_00 = 2 then actlim = 0;
  else                    actlim = .;
  if      LQ4_06 = 1 then reason_stroke = 1;
  else if LQ4_06 = 0 then reason_stroke = 0;
  else                    reason_stroke = .;

  cc = ( age >= 65 and lf_total ne . and stroke ne .
         and agec ne . and sex ne . and edu_c ne . and incm_c ne .
         and htn ne . and dm ne . and dlp ne . and phq ne . );

  /*--- domains for block A ---*/
  /* A1: persistent vs no stroke, full                                   */
  ccA1 = (cc = 1 and seq in (0,3));
  /* A2: same, restricted to those with a non-missing activity-limitation */
  ccA2 = (cc = 1 and seq in (0,3) and actlim ne .);
  /* A3: same, EXCLUDING persistent-sequelae participants who named
         stroke as the reason for their activity limitation              */
  ccA3 = (cc = 1 and seq in (0,3) and not (seq = 3 and reason_stroke = 1));
  /* A4: restricted to participants reporting NO activity limitation      */
  ccA4 = (cc = 1 and seq in (0,3) and actlim = 0);

  /*--- domain for block B: whole analytic cohort ---*/
  ccB = (cc = 1);
run;

title "CHECK - analytic cohort must be 1665 (81 stroke / 1584 no stroke)";
proc freq data=an; where cc=1; tables stroke seq / missing; run;
title;


/*===========================================================================
  BLOCK A - CONCEPTUAL OVERLAP BETWEEN SEQUELAE STATUS AND LF-10
            (reviewer comment #4)
===========================================================================*/

%macro pers(domvar=, extra=, tag=, label=);
proc surveyreg data=an;
  strata kstrata; cluster psu; weight wt_itvex;
  domain &domvar.;
  class agec sex edu_c incm_c htn dm dlp &extra.;
  model lf_total = seq_pers agec sex edu_c incm_c htn dm dlp phq &extra.
        / solution clparm;
  ods output ParameterEstimates = _pe&tag.;
run;
data _res&tag.;
  set _pe&tag.;
  length Model $60;
  Model = "&label.";
  if &domvar. = 1;
  if Parameter = 'seq_pers';
  keep Model Estimate StdErr LowerCL UpperCL Probt;
run;
%mend pers;

/* A1  reference model: persistent sequelae vs no stroke                    */
%pers(domvar=ccA1, tag=A1, label=%str(A1 Persistent sequelae vs no stroke));

/* A2  additionally adjusted for the presence of any activity limitation.
       If persistent sequelae merely marked "being disabled", the estimate
       should collapse here.                                               */
%pers(domvar=ccA2, extra=actlim, tag=A2, label=%str(A2 Additionally adjusted for activity limitation));

/* A3  excluding persistent-sequelae participants who attributed their
       activity limitation to stroke - the most conservative test of
       conceptual overlap                                                  */
%pers(domvar=ccA3, tag=A3, label=%str(A3 Excluding those naming stroke as the reason));

/* A4  restricted to participants with no activity limitation at all       */
%pers(domvar=ccA4, tag=A4, label=%str(A4 Restricted to no activity limitation));

data A_overlap_models;
  set _resA1 _resA2 _resA3 _resA4;
run;

/* A5  how much of the variance in LF-10 does sequelae status add?
       Weighted OLS R-square; unweighted design, reported descriptively.   */
proc reg data=an outest=_r_cov  rsquare noprint;
  where cc = 1;
  weight wt_itvex;
  model lf_total = agec sex edu_c incm_c htn dm dlp phq;
run; quit;
proc reg data=an outest=_r_full rsquare noprint;
  where cc = 1;
  weight wt_itvex;
  model lf_total = seq_none seq_resv seq_pers agec sex edu_c incm_c htn dm dlp phq;
run; quit;
proc reg data=an outest=_r_seq  rsquare noprint;
  where cc = 1;
  weight wt_itvex;
  model lf_total = seq_none seq_resv seq_pers;
run; quit;

data A_incremental_r2;
  length Model $46;
  set _r_seq(in=a) _r_cov(in=b) _r_full(in=c);
  if a then Model = 'Sequelae status only';
  else if b then Model = 'Covariates only';
  else Model = 'Covariates + sequelae status';
  R2 = _RSQ_;
  keep Model R2;
run;

/* A6  cross-tabulation of activity limitation by sequelae stage           */
proc surveyfreq data=an;
  where cc = 1;
  strata kstrata; cluster psu; weight wt_itvex;
  tables seq * actlim / row;
  ods output CrossTabs = A_actlim_by_stage;
run;

/* A7  counts behind A3 (how many named stroke as the reason)             */
proc freq data=an;
  where cc = 1 and seq = 3;
  tables reason_stroke / missing;
  ods output OneWayFreqs = A_reason_counts;
run;


/*===========================================================================
  BLOCK B - LF-10 DISTRIBUTIONAL PROPERTIES
            (first application of the instrument in the KNHANES)
            Whole analytic cohort, n = 1,665
===========================================================================*/

/* B1  item means on the original 0-4 metric, plus ceiling and floor rates */
data anB;
  set an;
  array lf{10} LQ_LF1-LQ_LF10;
  array ce{10} ceil1-ceil10;
  array fl{10} floor1-floor10;
  do _j = 1 to 10;
    if lf{_j} ne . then do;
      ce{_j} = (lf{_j} = 4) * 100;
      fl{_j} = (lf{_j} = 0) * 100;
    end;
  end;
  drop _j;
  /* ceiling on the total score: every item answered "not difficult at all" */
  if lf_sum ne . then total_ceiling = (lf_sum = 40) * 100;
run;

proc surveymeans data=anB mean stderr;
  strata kstrata; cluster psu; weight wt_itvex;
  domain ccB;
  var LQ_LF1-LQ_LF10 ceil1-ceil10 floor1-floor10 total_ceiling lf_total;
  ods output Domain = B_item_distribution;
run;

/* B2 + B3  internal consistency and item-rest correlations
       (unweighted; Cronbach alpha is not a design-based statistic and is
        reported descriptively)

       NOTE: do NOT use the NOPRINT option here. PROC CORR builds its ODS
       objects while printing, so NOPRINT suppresses CronbachAlpha and
       CronbachAlphaDel entirely. ODS SELECT gives the same quiet output. */
ods select CronbachAlpha CronbachAlphaDel;
proc corr data=an alpha nomiss;
  where cc = 1;
  var LQ_LF1-LQ_LF10;
  ods output CronbachAlpha    = B_cronbach_alpha
             CronbachAlphaDel = B_item_rest;
run;
ods select all;


/*===========================================================================
  EXPORT
===========================================================================*/
ods excel file="&outxls." options(sheet_interval='none' embedded_titles='yes');
%macro sheet(ds, name);
  ods excel options(sheet_name="&name.");
  title "&name."; proc print data=&ds. noobs; run; title;
%mend sheet;

%sheet(A_overlap_models,    A_overlap_models);
%sheet(A_incremental_r2,    A_incremental_R2);
%sheet(A_actlim_by_stage,   A_actlim_by_stage);
%sheet(A_reason_counts,     A_reason_counts);
%sheet(B_item_distribution, B_item_distribution);
%sheet(B_cronbach_alpha,    B_cronbach_alpha);
%sheet(B_item_rest,         B_item_rest);
ods excel close;


/*===========================================================================
  EXPECTED VALUES  -  stop and report if these do not match

  CHECK              cc=1 -> 1665;  stroke 81 / 1584;  seq 0=1584 1=26 2=18 3=37

  BLOCK A  (lf_total, persistent sequelae vs no stroke)
    A1  full model                                approx  -9.0
    A2  + adjusted for activity limitation        approx  -6.8   (75% retained)
    A3  excluding stroke named as reason (n=25)   approx  -4.0   CI crosses 0
    A4  no activity limitation only    (n=17)     approx  -2.8   CI crosses 0
    A5  R2 sequelae only   approx 0.016
        R2 covariates only approx 0.354
        R2 both            approx 0.360   -> increment approx 0.006
    A6  activity limitation: no stroke 20.8% | none 37.5% | resolved 27.6%
        | persistent 55.1%
    A7  of the 37 persistent-sequelae participants, 12 named stroke

  BLOCK B  (whole cohort, n = 1,665)
    total-score ceiling (all items at maximum)    approx 31.0%
    item means, 0-4 metric:
      rising from a chair 3.45 | standing on tiptoe 3.31 | bending/kneeling 2.68
      walking 400 m 3.47 | climbing one flight 3.24 | small objects 3.75
      lifting 5 kg 3.47 | bathing 3.82 | public transport 3.68 | social 3.69
    item ceiling rates: bathing 89.2% highest, bending/kneeling 42.5% lowest
    Cronbach alpha, 10 items                      approx 0.905
    item-rest correlations                        0.58 to 0.76
===========================================================================*/
