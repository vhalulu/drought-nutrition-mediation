
use "$clean/hha_muac_ndvi_temp", clear

drop time 


//Checking panel balance 
summarize year month
tab year, missing
tab month, missing

//duplicates

duplicates report ward year month

* Check panel balance
tab ward, missing
* How many wards do you have?

* Check observations per ward
bysort ward: gen obs_per_ward = _N
tab obs_per_ward
* Should show how many observations each ward has

* Step 1: Create seasonal standardization FIRST (before tsset)
foreach var of varlist ndvi temp {
    bysort ward month: egen `var'_seasonal_mn = mean(`var')
    bysort ward month: egen `var'_seasonal_sd = sd(`var')  
    gen `var'_z_seas = (`var' - `var'_seasonal_mn) / `var'_seasonal_sd
}

* Step 2: THEN set up time series structure
gen time = ym(year, month) //This accepts TS operation
format time %tm
tsset ward time

order time ,after (month)

* Step 3: NOW create lags (should work)
forvalues i = 1/6 {
    gen ndvi_z_seas_lag`i' = l`i'.ndvi_z_seas
    gen temp_z_seas_lag`i' = l`i'.temp_z_seas
}

* Step 4: Create current period variables (lag0)
gen ndvi_z_seas_lag0 = ndvi_z_seas
gen temp_z_seas_lag0 = temp_z_seas

* Step 5A: Create multiple drought severity levels
foreach severity in mild moderate severe {
    if "`severity'" == "mild" {
        local ndvi_thresh = -0.5
        local temp_thresh = 0.5
    }
    else if "`severity'" == "moderate" {
        local ndvi_thresh = -1.0
        local temp_thresh = 1.0
    }
    else if "`severity'" == "severe" {
        local ndvi_thresh = -1.5
        local temp_thresh = 1.5
    }
    
    forvalues i = 0/6 {
        gen drought_ndvi_`severity'_lag`i' = (ndvi_z_seas_lag`i' < `ndvi_thresh') if !missing(ndvi_z_seas_lag`i')
        gen drought_temp_`severity'_lag`i' = (temp_z_seas_lag`i' > `temp_thresh') if !missing(temp_z_seas_lag`i')
    }
}

* Step 6A: Check drought frequencies (should be realistic now)
tab drought_ndvi_mild_lag0      // Should be ~30% drought
tab drought_ndvi_moderate_lag0  // Should be ~16% drought  
tab drought_ndvi_severe_lag0    // Should be ~7% drought


*Tmep also reasonable 

tab drought_temp_mild_lag0      
tab drought_temp_moderate_lag0  
tab drought_temp_severe_lag0    

*Tab malnourishment

sum is_mam 
sum is_at_risk   
sum is_sam
sum is_malnourished


//Visualize MUAC-z and drought count

gen drought_count = drought_ndvi_moderate_lag0 + drought_ndvi_moderate_lag1 + drought_ndvi_moderate_lag2 + drought_ndvi_moderate_lag3 + drought_ndvi_moderate_lag4 + drought_ndvi_moderate_lag5 + drought_ndvi_moderate_lag6

* Create drought exposure groups for better power
gen drought_recent = (drought_ndvi_moderate_lag0 + drought_ndvi_moderate_lag1 + drought_ndvi_moderate_lag2)/3
gen drought_distant = (drought_ndvi_moderate_lag3 + drought_ndvi_moderate_lag4 + drought_ndvi_moderate_lag5 + drought_ndvi_moderate_lag6)/4


//temp
gen drought_recent1 = (drought_temp_moderate_lag0 + drought_temp_moderate_lag1 + drought_temp_moderate_lag2)/3
gen drought_distant1 = (drought_temp_moderate_lag3 + drought_temp_moderate_lag4 + drought_temp_moderate_lag5+drought_temp_moderate_lag6)/4


// First, label the variables before running regressions
label variable drought_recent "Recent drought"
label variable drought_distant "Distant drought" 
label variable child_sex_male "Child male"
label variable agegroup1 "Younger age group (6-24 months)"
label variable head_some_educ "Head has some education"
label variable head_sex_male "Male household head"
label variable suffered_illness "Child suffered illness"

//
// Create comprehensive summary statistics table with all variables

estpost summarize muac muac_z is_mam is_sam is_malnourished ///
    drought_recent drought_distant ndvi ndvi_z_seas ///
	keeplivestock milkanimals income_livestock ///
    hfc_milkdays_clean hfc_graindays_clean hfc_meatdays_clean ///
    hfc_pulsesnutsdays_clean hfc_otherfruitsdays_clean hfc_othervegdays_clean ///
    child_sex_male agegroup1 agegroup2 head_some_educ head_sex_male suffered_illness ///
    received_food_aid age_child_months
	
	/*
	// Check age distribution and MUAC relationship
scatter muac age_months
corr muac age_months
// Should show strong positive correlation

// Check z-scores make sense by age
bysort agegroup: sum muac muac_z

// Look at a few specific cases
list age_months muac muac_z if _n <= 20
	
	*/

esttab using "summary_statistics.csv", replace ///
    cells("mean(fmt(3)) sd(fmt(3)) min(fmt(2)) max(fmt(2)) count(fmt(0))") ///
    coeflabels(muac "Mid-upperarm circumference (MM)" ///
				muac_z "MUAC z-score" ///
               is_mam "Moderate acute malnutrition (MAM)- zscore<-2" ///
               is_sam "Severe acute malnutrition (SAM) - zscore<-3" ///
               is_malnourished "Any malnutrition-SAM or MAM" ///
               drought_recent "Recent drought exposure" ///
               drought_distant "Distant drought exposure" ///
               ndvi "NDVI (raw)" ///
               ndvi_z_seas "NDVI z-score (seasonal)" ///
			   keeplivestock "Ratio keeping livestock" ///
			   milkanimals "Ratio milking animals" ///
			   income_livestock "Ratio obtaining income from livestock" ///
               hfc_milkdays_clean "Milk consumption days" ///
               hfc_graindays_clean "Grains consumption days" ///
               hfc_meatdays_clean "Meat consumption days" ///
               hfc_pulsesnutsdays_clean "Pulses/nuts consumption days" ///
               hfc_otherfruitsdays_clean "Other fruits consumption days" ///
               hfc_othervegdays_clean "Other vegetables consumption days" ///
               child_sex_male "Child male" ///
               agegroup1 "Younger age group (6-24 months)" ///
               agegroup2 "Older age group (25-59 months)" ///
               head_some_educ "Head has some education" ///
               head_sex_male "Male household head" ///
               suffered_illness "Child suffered illness" ///
               received_food_aid "Received food aid" ///
               age_child_months "Child age (months)") ///
    title("Table 1: Summary Statistics") ///
    nonumbers nomtitles ///
    addnotes("N=1,541 ward-month-year observations across 25 wards in Kenya's northern counties, 2016-2024." ///
             "MUAC z-scores standardized by WHO 2007 guidelines. Drought variables range 0-1." ///
             "Food consumption measured as days per week (0-7). Age groups are mutually exclusive.")	 

//Figures for visualization
// Figure 1: MUAC z-scores panel - grayscale
twoway (scatter muac_z drought_recent, mcolor(black) msize(vsmall)) ///
       (lowess muac_z drought_recent, lcolor(gs8) lwidth(medium)), ///
       xlabel(0(0.2)1) ylabel(-3(0.5)1) ///
       ytitle("MUAC Z-score") xtitle("Recent drought exposure") ///
       yline(-2 -3, lcolor(gs12) lpattern(dash)) ///
       legend(order(2 "MUAC z-score") position(6)) ///
       title("A. Recent Drought Effects") name(muac_recent, replace)

twoway (scatter muac_z drought_distant, mcolor(black) msize(vsmall)) ///
       (lowess muac_z drought_distant, lcolor(gs4) lwidth(medium)), ///
       xlabel(0(0.2)1) ylabel(-3(0.5)1) ///
       ytitle("") xtitle("Distant drought exposure") ///
       yline(-2 -3, lcolor(gs12) lpattern(dash)) ///
       legend(order(2 "MUAC z-score") position(6)) ///
       title("B. Distant Drought Effects") name(muac_distant, replace)
graph combine muac_recent muac_distant
graph export "$output/cluster_ward/figure1_muac_panel_grayscale.png", replace width(800) height(400)
//title("Figure 1: Child Nutrition by Drought Timing") ///
//note("Horizontal lines at -2 and -3 indicate moderate and severe malnutrition thresholds")
// Figure 2: Milk consumption panel  
// Figure 2: Milk consumption panel - grayscale
twoway (scatter hfc_milkdays_clean drought_recent, mcolor(black) msize(vsmall)) ///
       (lowess hfc_milkdays_clean drought_recent, lcolor(gs8) lwidth(medium)), ///
       xlabel(0(0.2)1) ylabel(0(1)7) ///
       ytitle("Milk days per week") xtitle("Recent drought exposure") ///
       legend(order(2 "Number of days consumed milk") position(6)) ///
       title("A. Recent Drought") name(milk_recent, replace)

twoway (scatter hfc_milkdays_clean drought_distant, mcolor(black) msize(vsmall)) ///
       (lowess hfc_milkdays_clean drought_distant, lcolor(gs4) lwidth(medium)), ///
       xlabel(0(0.2)1) ylabel(0(1)7) ///
       ytitle("") xtitle("Distant drought exposure") ///
       legend(order(2 "Number of days consumed milk") position(6)) ///
       title("B. Distant Drought") name(milk_distant, replace)
graph combine milk_recent milk_distant
graph export "$output/cluster_ward/figure2_milk_panel_grayscale.png", replace width(800) height(400)

// title("Figure 2: Milk Consumption by Drought Timing") ///
//note("Mediation pathway: Distant drought significantly reduces milk consumption")
// Figure 3: Pulses/nuts consumption panel - grayscale
twoway (scatter hfc_pulsesnutsdays_clean drought_recent, mcolor(black) msize(vsmall)) ///
       (lowess hfc_pulsesnutsdays_clean drought_recent, lcolor(gs8) lwidth(medium)), ///
       xlabel(0(0.2)1) ylabel(0(1)7) ///
       ytitle("Pulses/nuts days per week") xtitle("Recent drought exposure") ///
       legend(order(2 "Number of days consumed pulses/nuts") position(6)) ///
       title("A. Recent Drought") name(pulses_recent, replace)

twoway (scatter hfc_pulsesnutsdays_clean drought_distant, mcolor(black) msize(vsmall)) ///
       (lowess hfc_pulsesnutsdays_clean drought_distant, lcolor(gs4) lwidth(medium)), ///
       xlabel(0(0.2)1) ylabel(0(1)7) ///
       ytitle("") xtitle("Distant drought exposure") ///
       legend(order(2 "Number of days consumed pulses/nuts") position(6)) ///
       title("B. Distant Drought") name(pulses_distant, replace)
graph combine pulses_recent pulses_distant
graph export "$output/cluster_ward/figure3_pulses_panel_grayscale.png", replace width(800) height(400)

// title("Figure 3: Pulses/Nuts Consumption by Drought Timing") ///
//note("Mediation pathway: Recent drought significantly reduces pulses/nuts consumption")

*HOW LONG DOES IT TAKE FOR DROUGHT/NDVI TO IMPACT WELFARE VARIABLES

*MUAC

//Given the VIF results (lag5, lag6 report moderate multicolinearity, just above 5, a full model is fine
//Correctly 

// Run regressions for each lag
forvalues i=0/6 {
    reghdfe muac_z drought_ndvi_moderate_lag`i', absorb(time ward) vce(cluster ward)
    estimates store muac_z_ndvi_`i'
}

// Create coefficient plot with proper labels
coefplot muac_z_ndvi_0 muac_z_ndvi_1 muac_z_ndvi_2 muac_z_ndvi_3 muac_z_ndvi_4 muac_z_ndvi_5 muac_z_ndvi_6, ///
    xline(0, lcolor(gray) lpattern(dash)) ///
    drop(_cons) ///
    coeflabels(drought_ndvi_moderate_lag0 = "Current month" ///
               drought_ndvi_moderate_lag1 = "1 month lag" ///
               drought_ndvi_moderate_lag2 = "2 months lag" ///
               drought_ndvi_moderate_lag3 = "3 months lag" ///
               drought_ndvi_moderate_lag4 = "4 months lag" ///
               drought_ndvi_moderate_lag5 = "5 months lag" ///
               drought_ndvi_moderate_lag6 = "6 months lag") ///
    ytitle("Drought lag periods") ///
    xtitle("Effect on MUAC z-score") ///
    legend(off) ///
    graphregion(color(white)) plotregion(color(white))
// Save the graph
graph export "$output/cluster_ward/drought_impact_muac.png", replace width(800) height(600)
//title("Drought Effects on Child Nutrition by Lag Period") ///
//note("Effects of moderate drought (NDVI < -1 SD) on MUAC z-scores" ///
  //       "Confidence intervals shown. Time and ward fixed effects included.") ///


// Run regressions for milk consumption by NDVI drought lags
forvalues i=0/6 {
    reghdfe hfc_milkdays_clean drought_ndvi_moderate_lag`i', absorb(time ward) vce(cluster ward)
    estimates store milk_ndvi_`i'
}

// Create coefficient plot for milk-NDVI effects
coefplot milk_ndvi_0 milk_ndvi_1 milk_ndvi_2 milk_ndvi_3 milk_ndvi_4 milk_ndvi_5 milk_ndvi_6, ///
    xline(0, lcolor(gray) lpattern(dash)) ///
    drop(_cons) ///
    coeflabels(drought_ndvi_moderate_lag0 = "Current month" ///
               drought_ndvi_moderate_lag1 = "1 month lag" ///
               drought_ndvi_moderate_lag2 = "2 months lag" ///
               drought_ndvi_moderate_lag3 = "3 months lag" ///
               drought_ndvi_moderate_lag4 = "4 months lag" ///
               drought_ndvi_moderate_lag5 = "5 months lag" ///
               drought_ndvi_moderate_lag6 = "6 months lag") ///
    ytitle("Drought lag periods") ///
    xtitle("Effect on milk consumption days per week") ///
    legend(off) ///
    graphregion(color(white)) plotregion(color(white))

graph export "$output/cluster_ward/drought_milk_lags.png", replace width(800) height(600)
// title("Drought Effects on Milk Consumption by Lag Period") ///
//note("Effects of moderate drought (NDVI < -1 SD) on milk consumption" ///
         //"Confidence intervals shown. Time and ward fixed effects included.") ///


// Run regressions for pulses/nuts consumption by NDVI drought lags
forvalues i=0/6 {
    reghdfe hfc_pulsesnutsdays_clean drought_ndvi_moderate_lag`i', absorb(time ward) vce(cluster ward)
    estimates store pulses_ndvi_`i'
}

// Create coefficient plot for pulses/nuts-NDVI effects
coefplot pulses_ndvi_0 pulses_ndvi_1 pulses_ndvi_2 pulses_ndvi_3 pulses_ndvi_4 pulses_ndvi_5 pulses_ndvi_6, ///
    xline(0, lcolor(gray) lpattern(dash)) ///
    drop(_cons) ///
    coeflabels(drought_ndvi_moderate_lag0 = "Current month" ///
               drought_ndvi_moderate_lag1 = "1 month lag" ///
               drought_ndvi_moderate_lag2 = "2 months lag" ///
               drought_ndvi_moderate_lag3 = "3 months lag" ///
               drought_ndvi_moderate_lag4 = "4 months lag" ///
               drought_ndvi_moderate_lag5 = "5 months lag" ///
               drought_ndvi_moderate_lag6 = "6 months lag") ///
    ytitle("Drought lag periods") ///
    xtitle("Effect on pulses/nuts consumption days per week") ///
    legend(off) ///
    graphregion(color(white)) plotregion(color(white))

graph export "$output/cluster_ward/drought_pulses_lags.png", replace width(800) height(600)
// title("Drought Effects on Pulses/Nuts Consumption by Lag Period") ///
//    note("Effects of moderate drought (NDVI < -1 SD) on pulses/nuts consumption" ///
        // "Confidence intervals shown. Time and ward fixed effects included.") ///

//FINAL REGRESSION observations
//CORRECTED
// Step 1: Baseline drought effects only
reghdfe muac_z drought_recent drought_distant, absorb(time ward) vce(cluster ward)
estimates store muac_model1

// Step 2: Add child characteristics
reghdfe muac_z drought_recent drought_distant child_sex_male agegroup1, absorb(time ward) vce(cluster ward)
estimates store muac_model2

// Step 3: Add household head characteristics  
reghdfe muac_z drought_recent drought_distant child_sex_male agegroup1 ///
    head_some_educ head_sex_male, absorb(time ward) vce(cluster ward)
estimates store muac_model3

// Step 4: Add health controls (FINAL MODEL)
reghdfe muac_z drought_recent drought_distant child_sex_male agegroup1 ///
    head_some_educ head_sex_male suffered_illness, absorb(time ward) vce(cluster ward)
estimates store muac_model4

// Create comparison table with constant included
esttab muac_model1 muac_model2 muac_model3 muac_model4 using "drought_muac_totaleffects.csv", ///
    replace b(3) se(3) star(* 0.10 ** 0.05 *** 0.01) ///
    keep(drought_recent drought_distant child_sex_male agegroup1 head_some_educ head_sex_male suffered_illness _cons) ///
    order(drought_recent drought_distant child_sex_male agegroup1 head_some_educ head_sex_male suffered_illness _cons) ///
    coeflabels(drought_recent "Recent drought" ///
               drought_distant "Distant drought" ///
               child_sex_male "Child male" ///
               agegroup1 "Younger age group (6-24 months)" ///
               head_some_educ "Head has some education" ///
               head_sex_male "Male household head" ///
               suffered_illness "Child suffered illness" ///
               _cons "Constant") ///
    mtitles("(1)" "(2)" "(3)" "(4)") ///
    title("Progressive Addition of Controls: Total Effects of Drought Timing on Child Nutrition (MUAC z-scores)") ///
    addnotes("Robust standard errors in parentheses. Time and ward fixed effects included in all models.")
//Milk first stage 

// Step 1: Baseline drought effects only
reghdfe hfc_milkdays_clean drought_recent drought_distant, absorb(time ward) vce(cluster ward)
estimates store milk_first1

// Step 2: Add child characteristics
reghdfe hfc_milkdays_clean drought_recent drought_distant child_sex_male agegroup1, absorb(time ward) vce(cluster ward)
estimates store milk_first2

// Step 3: Add household head characteristics  
reghdfe hfc_milkdays_clean drought_recent drought_distant child_sex_male agegroup1 ///
    head_some_educ head_sex_male, absorb(time ward) vce(cluster ward)
estimates store milk_first3

// Step 4: Add health controls (FINAL MODEL)
reghdfe hfc_milkdays_clean drought_recent drought_distant child_sex_male agegroup1 ///
    head_some_educ head_sex_male suffered_illness, absorb(time ward) vce(cluster ward)
estimates store milk_first4

// Export milk first-stage table
esttab milk_first1 milk_first2 milk_first3 milk_first4 using "milk_firststage.csv", ///
    replace b(3) se(3) star(* 0.10 ** 0.05 *** 0.01) ///
    coeflabels(drought_recent "Recent drought" ///
               drought_distant "Distant drought" ///
               child_sex_male "Child male" ///
               agegroup1 "Younger age group (6-24 months)" ///
               head_some_educ "Head has some education" ///
               head_sex_male "Male household head" ///
               suffered_illness "Child suffered illness") ///
    mtitles("(1)" "(2)" "(3)" "(4)") ///
    title("First-Stage: Drought Effects on Milk Consumption Days") ///
    addnotes("Robust standard errors in parentheses. Time and ward fixed effects included.")

//Meat 
// Step 1: Baseline drought effects only
reghdfe hfc_meatdays_clean drought_recent drought_distant, absorb(time ward) vce(cluster ward)
estimates store meat_first1

// Step 2: Add child characteristics
reghdfe hfc_meatdays_clean drought_recent drought_distant child_sex_male agegroup1, absorb(time ward) vce(cluster ward)
estimates store meat_first2

// Step 3: Add household head characteristics  
reghdfe hfc_meatdays_clean drought_recent drought_distant child_sex_male agegroup1 ///
    head_some_educ head_sex_male, absorb(time ward) vce(cluster ward)
estimates store meat_first3

// Step 4: Add health controls (FINAL MODEL)
reghdfe hfc_meatdays_clean drought_recent drought_distant child_sex_male agegroup1 ///
    head_some_educ head_sex_male suffered_illness, absorb(time ward) vce(cluster ward)
estimates store meat_first4

// Export meat first-stage table
esttab meat_first1 meat_first2 meat_first3 meat_first4 using "meat_firststage.csv", ///
    replace b(3) se(3) star(* 0.10 ** 0.05 *** 0.01) ///
    coeflabels(drought_recent "Recent drought" ///
               drought_distant "Distant drought" ///
               child_sex_male "Child male" ///
               agegroup1 "Younger age group (6-24 months)" ///
               head_some_educ "Head has some education" ///
               head_sex_male "Male household head" ///
               suffered_illness "Child suffered illness") ///
    mtitles("(1)" "(2)" "(3)" "(4)") ///
    title("First-Stage: Drought Effects on Meat Consumption Days") ///
    addnotes("Robust standard errors in parentheses. Time and ward fixed effects included.")

//Grains
// Step 1: Baseline drought effects only
reghdfe hfc_graindays_clean drought_recent drought_distant, absorb(time ward) vce(cluster ward)
estimates store grains_first1

// Step 2: Add child characteristics
reghdfe hfc_graindays_clean drought_recent drought_distant child_sex_male agegroup1, absorb(time ward) vce(cluster ward)
estimates store grains_first2

// Step 3: Add household head characteristics  
reghdfe hfc_graindays_clean drought_recent drought_distant child_sex_male agegroup1 ///
    head_some_educ head_sex_male, absorb(time ward) vce(cluster ward)
estimates store grains_first3

// Step 4: Add health controls (FINAL MODEL)
reghdfe hfc_graindays_clean drought_recent drought_distant child_sex_male agegroup1 ///
    head_some_educ head_sex_male suffered_illness, absorb(time ward) vce(cluster ward)
estimates store grains_first4

// Export grains first-stage table
esttab grains_first1 grains_first2 grains_first3 grains_first4 using "grains_firststage.csv", ///
    replace b(3) se(3) star(* 0.10 ** 0.05 *** 0.01) ///
    coeflabels(drought_recent "Recent drought" ///
               drought_distant "Distant drought" ///
               child_sex_male "Child male" ///
               agegroup1 "Younger age group (6-24 months)" ///
               head_some_educ "Head has some education" ///
               head_sex_male "Male household head" ///
               suffered_illness "Child suffered illness") ///
    mtitles("(1)" "(2)" "(3)" "(4)") ///
    title("First-Stage: Drought Effects on Grains Consumption Days") ///
    addnotes("Robust standard errors in parentheses. Time and ward fixed effects included.")

//Pulses/Nuts
// Step 1: Baseline drought effects only
reghdfe hfc_pulsesnutsdays_clean drought_recent drought_distant, absorb(time ward) vce(cluster ward)
estimates store pulses_first1

// Step 2: Add child characteristics
reghdfe hfc_pulsesnutsdays_clean drought_recent drought_distant child_sex_male agegroup1, absorb(time ward) vce(cluster ward)
estimates store pulses_first2

// Step 3: Add household head characteristics  
reghdfe hfc_pulsesnutsdays_clean drought_recent drought_distant child_sex_male agegroup1 ///
    head_some_educ head_sex_male, absorb(time ward) vce(cluster ward)
estimates store pulses_first3

// Step 4: Add health controls (FINAL MODEL)
reghdfe hfc_pulsesnutsdays_clean drought_recent drought_distant child_sex_male agegroup1 ///
    head_some_educ head_sex_male suffered_illness, absorb(time ward) vce(cluster ward)
estimates store pulses_first4

// Export pulses first-stage table
esttab pulses_first1 pulses_first2 pulses_first3 pulses_first4 using "pulses_firststage.csv", ///
    replace b(3) se(3) star(* 0.10 ** 0.05 *** 0.01) ///
    coeflabels(drought_recent "Recent drought" ///
               drought_distant "Distant drought" ///
               child_sex_male "Child male" ///
               agegroup1 "Younger age group (6-24 months)" ///
               head_some_educ "Head has some education" ///
               head_sex_male "Male household head" ///
               suffered_illness "Child suffered illness") ///
    mtitles("(1)" "(2)" "(3)" "(4)") ///
    title("First-Stage: Drought Effects on Pulses/Nuts Consumption Days") ///
    addnotes("Robust standard errors in parentheses. Time and ward fixed effects included.")
//OTHER FRUITS 
	
// Step 1: Baseline drought effects only
reghdfe hfc_otherfruitsdays_clean drought_recent drought_distant, absorb(time ward) vce(cluster ward)
estimates store fruits_first1

// Step 2: Add child characteristics
reghdfe hfc_otherfruitsdays_clean drought_recent drought_distant child_sex_male agegroup1, absorb(time ward) vce(cluster ward)
estimates store fruits_first2

// Step 3: Add household head characteristics  
reghdfe hfc_otherfruitsdays_clean drought_recent drought_distant child_sex_male agegroup1 ///
    head_some_educ head_sex_male, absorb(time ward) vce(cluster ward)
estimates store fruits_first3

// Step 4: Add health controls (FINAL MODEL)
reghdfe hfc_otherfruitsdays_clean drought_recent drought_distant child_sex_male agegroup1 ///
    head_some_educ head_sex_male suffered_illness, absorb(time ward) vce(cluster ward)
estimates store fruits_first4

// Export fruits first-stage table
esttab fruits_first1 fruits_first2 fruits_first3 fruits_first4 using "fruits_firststage.csv", ///
    replace b(3) se(3) star(* 0.10 ** 0.05 *** 0.01) ///
    coeflabels(drought_recent "Recent drought" ///
               drought_distant "Distant drought" ///
               child_sex_male "Child male" ///
               agegroup1 "Younger age group (6-24 months)" ///
               head_some_educ "Head has some education" ///
               head_sex_male "Male household head" ///
               suffered_illness "Child suffered illness") ///
    mtitles("(1)" "(2)" "(3)" "(4)") ///
    title("First-Stage: Drought Effects on Other Fruits Consumption Days") ///
    addnotes("Robust standard errors in parentheses. Time and ward fixed effects included.")
//OTHER VEGETABLES
// Step 1: Baseline drought effects only
reghdfe hfc_othervegdays_clean drought_recent drought_distant, absorb(time ward) vce(cluster ward)
estimates store vegetables_first1

// Step 2: Add child characteristics
reghdfe hfc_othervegdays_clean drought_recent drought_distant child_sex_male agegroup1, absorb(time ward) vce(cluster ward)
estimates store vegetables_first2

// Step 3: Add household head characteristics  
reghdfe hfc_othervegdays_clean drought_recent drought_distant child_sex_male agegroup1 ///
    head_some_educ head_sex_male, absorb(time ward) vce(cluster ward)
estimates store vegetables_first3

// Step 4: Add health controls (FINAL MODEL)
reghdfe hfc_othervegdays_clean drought_recent drought_distant child_sex_male agegroup1 ///
    head_some_educ head_sex_male suffered_illness, absorb(time ward) vce(cluster ward)
estimates store vegetables_first4

// Export vegetables first-stage table
esttab vegetables_first1 vegetables_first2 vegetables_first3 vegetables_first4 using "vegetables_firststage.csv", ///
    replace b(3) se(3) star(* 0.10 ** 0.05 *** 0.01) ///
    coeflabels(drought_recent "Recent drought" ///
               drought_distant "Distant drought" ///
               child_sex_male "Child male" ///
               agegroup1 "Younger age group (6-24 months)" ///
               head_some_educ "Head has some education" ///
               head_sex_male "Male household head" ///
               suffered_illness "Child suffered illness") ///
    mtitles("(1)" "(2)" "(3)" "(4)") ///
    title("First-Stage: Drought Effects on Other Vegetables Consumption Days") ///
    addnotes("Robust standard errors in parentheses. Time and ward fixed effects included.")
//MEDIATION
// Step 1: Baseline drought + milk effects only
reghdfe muac_z drought_recent drought_distant hfc_milkdays_clean, absorb(time ward) vce(cluster ward)
estimates store milk_med1

// Step 2: Add child characteristics
reghdfe muac_z drought_recent drought_distant hfc_milkdays_clean child_sex_male agegroup1, absorb(time ward) vce(cluster ward)
estimates store milk_med2

// Step 3: Add household head characteristics  
reghdfe muac_z drought_recent drought_distant hfc_milkdays_clean child_sex_male agegroup1 ///
    head_some_educ head_sex_male, absorb(time ward) vce(cluster ward)
estimates store milk_med3

// Step 4: Add health controls (FINAL MODEL)
reghdfe muac_z drought_recent drought_distant hfc_milkdays_clean child_sex_male agegroup1 ///
    head_some_educ head_sex_male suffered_illness, absorb(time ward) vce(cluster ward)
estimates store milk_med4

// Export milk mediation table
esttab milk_med1 milk_med2 milk_med3 milk_med4 using "milk_mediation.csv", ///
    replace b(3) se(3) star(* 0.10 ** 0.05 *** 0.01) ///
    keep(drought_recent drought_distant hfc_milkdays_clean child_sex_male agegroup1 head_some_educ head_sex_male suffered_illness _cons) ///
    order(drought_recent drought_distant hfc_milkdays_clean child_sex_male agegroup1 head_some_educ head_sex_male suffered_illness _cons) ///
    coeflabels(drought_recent "Recent drought" ///
               drought_distant "Distant drought" ///
               hfc_milkdays_clean "Milk consumption days" ///
               child_sex_male "Child male" ///
               agegroup1 "Younger age group (6-24 months)" ///
               head_some_educ "Head has some education" ///
               head_sex_male "Male household head" ///
               suffered_illness "Child suffered illness" ///
               _cons "Constant") ///
    mtitles("(1)" "(2)" "(3)" "(4)") ///
    title("Mediation Model: Drought Effects on Child Nutrition via Milk Consumption") ///
    addnotes("Robust standard errors in parentheses. Time and ward fixed effects included.")

//Meat 
// Step 1: Baseline drought + meat effects only
reghdfe muac_z drought_recent drought_distant hfc_meatdays_clean, absorb(time ward) vce(cluster ward)
estimates store meat_med1

// Step 2: Add child characteristics
reghdfe muac_z drought_recent drought_distant hfc_meatdays_clean child_sex_male agegroup1, absorb(time ward) vce(cluster ward)
estimates store meat_med2

// Step 3: Add household head characteristics  
reghdfe muac_z drought_recent drought_distant hfc_meatdays_clean child_sex_male agegroup1 ///
    head_some_educ head_sex_male, absorb(time ward) vce(cluster ward)
estimates store meat_med3

// Step 4: Add health controls (FINAL MODEL)
reghdfe muac_z drought_recent drought_distant hfc_meatdays_clean child_sex_male agegroup1 ///
    head_some_educ head_sex_male suffered_illness, absorb(time ward) vce(cluster ward)
estimates store meat_med4

// Export meat mediation table
esttab meat_med1 meat_med2 meat_med3 meat_med4 using "meat_mediation.csv", ///
    replace b(3) se(3) star(* 0.10 ** 0.05 *** 0.01) ///
    keep(drought_recent drought_distant hfc_meatdays_clean child_sex_male agegroup1 head_some_educ head_sex_male suffered_illness _cons) ///
    order(drought_recent drought_distant hfc_meatdays_clean child_sex_male agegroup1 head_some_educ head_sex_male suffered_illness _cons) ///
    coeflabels(drought_recent "Recent drought" ///
               drought_distant "Distant drought" ///
               hfc_meatdays_clean "Meat consumption days" ///
               child_sex_male "Child male" ///
               agegroup1 "Younger age group (6-24 months)" ///
               head_some_educ "Head has some education" ///
               head_sex_male "Male household head" ///
               suffered_illness "Child suffered illness" ///
               _cons "Constant") ///
    mtitles("(1)" "(2)" "(3)" "(4)") ///
    title("Mediation Model: Drought Effects on Child Nutrition via Meat Consumption") ///
    addnotes("Robust standard errors in parentheses. Time and ward fixed effects included.")
//Grains
// Step 1: Baseline drought + grains effects only
reghdfe muac_z drought_recent drought_distant hfc_graindays_clean, absorb(time ward) vce(cluster ward)
estimates store grains_med1

// Step 2: Add child characteristics
reghdfe muac_z drought_recent drought_distant hfc_graindays_clean child_sex_male agegroup1, absorb(time ward) vce(cluster ward)
estimates store grains_med2

// Step 3: Add household head characteristics  
reghdfe muac_z drought_recent drought_distant hfc_graindays_clean child_sex_male agegroup1 ///
    head_some_educ head_sex_male, absorb(time ward) vce(cluster ward)
estimates store grains_med3

// Step 4: Add health controls (FINAL MODEL)
reghdfe muac_z drought_recent drought_distant hfc_graindays_clean child_sex_male agegroup1 ///
    head_some_educ head_sex_male suffered_illness, absorb(time ward) vce(cluster ward)
estimates store grains_med4

// Export grains mediation table
esttab grains_med1 grains_med2 grains_med3 grains_med4 using "grains_mediation.csv", ///
    replace b(3) se(3) star(* 0.10 ** 0.05 *** 0.01) ///
    keep(drought_recent drought_distant hfc_graindays_clean child_sex_male agegroup1 head_some_educ head_sex_male suffered_illness _cons) ///
    order(drought_recent drought_distant hfc_graindays_clean child_sex_male agegroup1 head_some_educ head_sex_male suffered_illness _cons) ///
    coeflabels(drought_recent "Recent drought" ///
               drought_distant "Distant drought" ///
               hfc_graindays_clean "Grains consumption days" ///
               child_sex_male "Child male" ///
               agegroup1 "Younger age group (6-24 months)" ///
               head_some_educ "Head has some education" ///
               head_sex_male "Male household head" ///
               suffered_illness "Child suffered illness" ///
               _cons "Constant") ///
    mtitles("(1)" "(2)" "(3)" "(4)") ///
    title("Mediation Model: Drought Effects on Child Nutrition via Grains Consumption") ///
    addnotes("Robust standard errors in parentheses. Time and ward fixed effects included.")	
	
//Pulses/Nuts	
// Step 1: Baseline drought + pulses effects only
reghdfe muac_z drought_recent drought_distant hfc_pulsesnutsdays_clean, absorb(time ward) vce(cluster ward)
estimates store pulses_med1

// Step 2: Add child characteristics
reghdfe muac_z drought_recent drought_distant hfc_pulsesnutsdays_clean child_sex_male agegroup1, absorb(time ward) vce(cluster ward)
estimates store pulses_med2

// Step 3: Add household head characteristics  
reghdfe muac_z drought_recent drought_distant hfc_pulsesnutsdays_clean child_sex_male agegroup1 ///
    head_some_educ head_sex_male, absorb(time ward) vce(cluster ward)
estimates store pulses_med3

// Step 4: Add health controls (FINAL MODEL)
reghdfe muac_z drought_recent drought_distant hfc_pulsesnutsdays_clean child_sex_male agegroup1 ///
    head_some_educ head_sex_male suffered_illness, absorb(time ward) vce(cluster ward)
estimates store pulses_med4

// Export pulses mediation table
esttab pulses_med1 pulses_med2 pulses_med3 pulses_med4 using "pulses_mediation.csv", ///
    replace b(3) se(3) star(* 0.10 ** 0.05 *** 0.01) ///
    keep(drought_recent drought_distant hfc_pulsesnutsdays_clean child_sex_male agegroup1 head_some_educ head_sex_male suffered_illness _cons) ///
    order(drought_recent drought_distant hfc_pulsesnutsdays_clean child_sex_male agegroup1 head_some_educ head_sex_male suffered_illness _cons) ///
    coeflabels(drought_recent "Recent drought" ///
               drought_distant "Distant drought" ///
               hfc_pulsesnutsdays_clean "Pulses/nuts consumption days" ///
               child_sex_male "Child male" ///
               agegroup1 "Younger age group (6-24 months)" ///
               head_some_educ "Head has some education" ///
               head_sex_male "Male household head" ///
               suffered_illness "Child suffered illness" ///
               _cons "Constant") ///
    mtitles("(1)" "(2)" "(3)" "(4)") ///
    title("Mediation Model: Drought Effects on Child Nutrition via Pulses/Nuts Consumption") ///
    addnotes("Robust standard errors in parentheses. Time and ward fixed effects included.")
//Other fruits 
	
// Step 1: Baseline drought + fruits effects only
reghdfe muac_z drought_recent drought_distant hfc_otherfruitsdays_clean, absorb(time ward) vce(cluster ward)
estimates store fruits_med1

// Step 2: Add child characteristics
reghdfe muac_z drought_recent drought_distant hfc_otherfruitsdays_clean child_sex_male agegroup1, absorb(time ward) vce(cluster ward)
estimates store fruits_med2

// Step 3: Add household head characteristics  
reghdfe muac_z drought_recent drought_distant hfc_otherfruitsdays_clean child_sex_male agegroup1 ///
    head_some_educ head_sex_male, absorb(time ward) vce(cluster ward)
estimates store fruits_med3

// Step 4: Add health controls (FINAL MODEL)
reghdfe muac_z drought_recent drought_distant hfc_otherfruitsdays_clean child_sex_male agegroup1 ///
    head_some_educ head_sex_male suffered_illness, absorb(time ward) vce(cluster ward)
estimates store fruits_med4

// Export fruits mediation table
esttab fruits_med1 fruits_med2 fruits_med3 fruits_med4 using "fruits_mediation.csv", ///
    replace b(3) se(3) star(* 0.10 ** 0.05 *** 0.01) ///
    keep(drought_recent drought_distant hfc_otherfruitsdays_clean child_sex_male agegroup1 head_some_educ head_sex_male suffered_illness _cons) ///
    order(drought_recent drought_distant hfc_otherfruitsdays_clean child_sex_male agegroup1 head_some_educ head_sex_male suffered_illness _cons) ///
    coeflabels(drought_recent "Recent drought" ///
               drought_distant "Distant drought" ///
               hfc_otherfruitsdays_clean "Other fruits consumption days" ///
               child_sex_male "Child male" ///
               agegroup1 "Younger age group (6-24 months)" ///
               head_some_educ "Head has some education" ///
               head_sex_male "Male household head" ///
               suffered_illness "Child suffered illness" ///
               _cons "Constant") ///
    mtitles("(1)" "(2)" "(3)" "(4)") ///
    title("Mediation Model: Drought Effects on Child Nutrition via Other Fruits Consumption") ///
    addnotes("Robust standard errors in parentheses. Time and ward fixed effects included.")
//Other veges 	
// Step 1: Baseline drought + vegetables effects only
reghdfe muac_z drought_recent drought_distant hfc_othervegdays_clean, absorb(time ward) vce(cluster ward)
estimates store vegetables_med1

// Step 2: Add child characteristics
reghdfe muac_z drought_recent drought_distant hfc_othervegdays_clean child_sex_male agegroup1, absorb(time ward) vce(cluster ward)
estimates store vegetables_med2

// Step 3: Add household head characteristics  
reghdfe muac_z drought_recent drought_distant hfc_othervegdays_clean child_sex_male agegroup1 ///
    head_some_educ head_sex_male, absorb(time ward) vce(cluster ward)
estimates store vegetables_med3

// Step 4: Add health controls (FINAL MODEL)
reghdfe muac_z drought_recent drought_distant hfc_othervegdays_clean child_sex_male agegroup1 ///
    head_some_educ head_sex_male suffered_illness, absorb(time ward) vce(cluster ward)
estimates store vegetables_med4

// Export vegetables mediation table
esttab vegetables_med1 vegetables_med2 vegetables_med3 vegetables_med4 using "vegetables_mediation.csv", ///
    replace b(3) se(3) star(* 0.10 ** 0.05 *** 0.01) ///
    keep(drought_recent drought_distant hfc_othervegdays_clean child_sex_male agegroup1 head_some_educ head_sex_male suffered_illness _cons) ///
    order(drought_recent drought_distant hfc_othervegdays_clean child_sex_male agegroup1 head_some_educ head_sex_male suffered_illness _cons) ///
    coeflabels(drought_recent "Recent drought" ///
               drought_distant "Distant drought" ///
               hfc_othervegdays_clean "Other vegetables consumption days" ///
               child_sex_male "Child male" ///
               agegroup1 "Younger age group (6-24 months)" ///
               head_some_educ "Head has some education" ///
               head_sex_male "Male household head" ///
               suffered_illness "Child suffered illness" ///
               _cons "Constant") ///
    mtitles("(1)" "(2)" "(3)" "(4)") ///
    title("Mediation Model: Drought Effects on Child Nutrition via Other Vegetables Consumption") ///
    addnotes("Robust standard errors in parentheses. Time and ward fixed effects included.")
	
//// Phase 4: Mediation Calculations - Sobel Tests for All Pathways
// ================================================================

// Define coefficients and standard errors from your final models (Step 4)
// You'll need to extract these from your regression outputs

// MILK PATHWAY
// From milk_first4 and milk_med4
scalar a_milk_recent = [0.016]
scalar a_milk_distant = [-0.660] 
scalar se_a_milk_recent = [0.181]
scalar se_a_milk_distant = [0.187]
scalar b_milk = [0.018]
scalar se_b_milk = [0.006]

// Calculate Sobel tests for milk
scalar sobel_milk_recent = (a_milk_recent * b_milk) / sqrt((b_milk^2 * se_a_milk_recent^2) + (a_milk_recent^2 * se_b_milk^2))
scalar sobel_milk_distant = (a_milk_distant * b_milk) / sqrt((b_milk^2 * se_a_milk_distant^2) + (a_milk_distant^2 * se_b_milk^2))
scalar p_milk_recent = 2 * (1 - normal(abs(sobel_milk_recent)))
scalar p_milk_distant = 2 * (1 - normal(abs(sobel_milk_distant)))

// MEAT PATHWAY  
scalar a_meat_recent = [-0.046]
scalar a_meat_distant = [-0.037]
scalar se_a_meat_recent = [0.070] 
scalar se_a_meat_distant = [0.069]
scalar b_meat = [0.044]
scalar se_b_meat = [0.014]

// Calculate Sobel tests for meat
scalar sobel_meat_recent = (a_meat_recent * b_meat) / sqrt((b_meat^2 * se_a_meat_recent^2) + (a_meat_recent^2 * se_b_meat^2))
scalar sobel_meat_distant = (a_meat_distant * b_meat) / sqrt((b_meat^2 * se_a_meat_distant^2) + (a_meat_distant^2 * se_b_meat^2))
scalar p_meat_recent = 2 * (1 - normal(abs(sobel_meat_recent)))
scalar p_meat_distant = 2 * (1 - normal(abs(sobel_meat_distant)))

// GRAINS PATHWAY
scalar a_grains_recent = [-0.238]
scalar a_grains_distant = [-0.221]
scalar se_a_grains_recent = [0.139]
scalar se_a_grains_distant = [0.144] 
scalar b_grains = [0.017]
scalar se_b_grains = [0.007]

// Calculate Sobel tests for grains
scalar sobel_grains_recent = (a_grains_recent * b_grains) / sqrt((b_grains^2 * se_a_grains_recent^2) + (a_grains_recent^2 * se_b_grains^2))
scalar sobel_grains_distant = (a_grains_distant * b_grains) / sqrt((b_grains^2 * se_a_grains_distant^2) + (a_grains_distant^2 * se_b_grains^2))
scalar p_grains_recent = 2 * (1 - normal(abs(sobel_grains_recent)))
scalar p_grains_distant = 2 * (1 - normal(abs(sobel_grains_distant)))

// PULSES/NUTS PATHWAY
scalar a_pulses_recent = [-0.469]
scalar a_pulses_distant = [-0.149]
scalar se_a_pulses_recent = [0.133]
scalar se_a_pulses_distant = [0.143]
scalar b_pulses = [0.051]
scalar se_b_pulses = [0.008]

// Calculate Sobel tests for pulses
scalar sobel_pulses_recent = (a_pulses_recent * b_pulses) / sqrt((b_pulses^2 * se_a_pulses_recent^2) + (a_pulses_recent^2 * se_b_pulses^2))
scalar sobel_pulses_distant = (a_pulses_distant * b_pulses) / sqrt((b_pulses^2 * se_a_pulses_distant^2) + (a_pulses_distant^2 * se_b_pulses^2))
scalar p_pulses_recent = 2 * (1 - normal(abs(sobel_pulses_recent)))
scalar p_pulses_distant = 2 * (1 - normal(abs(sobel_pulses_distant)))

// FRUITS PATHWAY
scalar a_fruits_recent = [0.016]
scalar a_fruits_distant = [0.042]
scalar se_a_fruits_recent = [0.038]
scalar se_a_fruits_distant = [0.037]
scalar b_fruits = [0.073]
scalar se_b_fruits = [0.029]

// Calculate Sobel tests for fruits
scalar sobel_fruits_recent = (a_fruits_recent * b_fruits) / sqrt((b_fruits^2 * se_a_fruits_recent^2) + (a_fruits_recent^2 * se_b_fruits^2))
scalar sobel_fruits_distant = (a_fruits_distant * b_fruits) / sqrt((b_fruits^2 * se_a_fruits_distant^2) + (a_fruits_distant^2 * se_b_fruits^2))
scalar p_fruits_recent = 2 * (1 - normal(abs(sobel_fruits_recent)))
scalar p_fruits_distant = 2 * (1 - normal(abs(sobel_fruits_distant)))

// VEGETABLES PATHWAY
scalar a_vegetables_recent = [-0.066]
scalar a_vegetables_distant = [0.009]
scalar se_a_vegetables_recent = [0.103]
scalar se_a_vegetables_distant = [0.105]
scalar b_vegetables = [0.043]
scalar se_b_vegetables = [0.010]

// Calculate Sobel tests for vegetables
scalar sobel_vegetables_recent = (a_vegetables_recent * b_vegetables) / sqrt((b_vegetables^2 * se_a_vegetables_recent^2) + (a_vegetables_recent^2 * se_b_vegetables^2))
scalar sobel_vegetables_distant = (a_vegetables_distant * b_vegetables) / sqrt((b_vegetables^2 * se_a_vegetables_distant^2) + (a_vegetables_distant^2 * se_b_vegetables^2))
scalar p_vegetables_recent = 2 * (1 - normal(abs(sobel_vegetables_recent)))
scalar p_vegetables_distant = 2 * (1 - normal(abs(sobel_vegetables_distant)))

// DISPLAY RESULTS
display "=========================================="
display "MEDIATION ANALYSIS RESULTS"
display "=========================================="
display ""

// Total effects (from your total effects model final specification)
scalar total_recent = [-0.110]
scalar total_distant = [-0.094]

display "MILK PATHWAY:"
display "  Recent drought indirect effect: " (a_milk_recent * b_milk)
display "  Recent drought % mediation: " ((a_milk_recent * b_milk) / total_recent) * 100 "%"
display "  Recent drought Sobel z: " sobel_milk_recent " (p=" p_milk_recent ")"
display "  Distant drought indirect effect: " (a_milk_distant * b_milk)
display "  Distant drought % mediation: " ((a_milk_distant * b_milk) / total_distant) * 100 "%"
display "  Distant drought Sobel z: " sobel_milk_distant " (p=" p_milk_distant ")"
display ""

// Repeat similar display blocks for all other pathways...

display "SUMMARY OF SIGNIFICANT PATHWAYS (p<0.05):"
display "==========================================="
if p_milk_recent < 0.05 {
    display "✓ Recent drought → Milk: " ((a_milk_recent * b_milk) / total_recent) * 100 "% mediation"
}
if p_milk_distant < 0.05 {
    display "✓ Distant drought → Milk: " ((a_milk_distant * b_milk) / total_distant) * 100 "% mediation"
}
// Continue for all pathways...

// Export results to CSV
capture file close results
file open results using "$output/cluster_ward/mediation_results.csv", write replace
file write results "Food,Drought_Type,First_Stage_Coef,Mediator_Coef,Indirect_Effect,Percent_Mediation,Sobel_Z,P_Value" _n

// Milk
file write results "Milk,Recent," (a_milk_recent) "," (b_milk) "," (a_milk_recent * b_milk) "," (((a_milk_recent * b_milk) / total_recent) * 100) "," (sobel_milk_recent) "," (p_milk_recent) _n
file write results "Milk,Distant," (a_milk_distant) "," (b_milk) "," (a_milk_distant * b_milk) "," (((a_milk_distant * b_milk) / total_distant) * 100) "," (sobel_milk_distant) "," (p_milk_distant) _n

// Meat
file write results "Meat,Recent," (a_meat_recent) "," (b_meat) "," (a_meat_recent * b_meat) "," (((a_meat_recent * b_meat) / total_recent) * 100) "," (sobel_meat_recent) "," (p_meat_recent) _n
file write results "Meat,Distant," (a_meat_distant) "," (b_meat) "," (a_meat_distant * b_meat) "," (((a_meat_distant * b_meat) / total_distant) * 100) "," (sobel_meat_distant) "," (p_meat_distant) _n

// Grains
file write results "Grains,Recent," (a_grains_recent) "," (b_grains) "," (a_grains_recent * b_grains) "," (((a_grains_recent * b_grains) / total_recent) * 100) "," (sobel_grains_recent) "," (p_grains_recent) _n
file write results "Grains,Distant," (a_grains_distant) "," (b_grains) "," (a_grains_distant * b_grains) "," (((a_grains_distant * b_grains) / total_distant) * 100) "," (sobel_grains_distant) "," (p_grains_distant) _n

// Pulses/Nuts
file write results "PulsesNuts,Recent," (a_pulses_recent) "," (b_pulses) "," (a_pulses_recent * b_pulses) "," (((a_pulses_recent * b_pulses) / total_recent) * 100) "," (sobel_pulses_recent) "," (p_pulses_recent) _n
file write results "PulsesNuts,Distant," (a_pulses_distant) "," (b_pulses) "," (a_pulses_distant * b_pulses) "," (((a_pulses_distant * b_pulses) / total_distant) * 100) "," (sobel_pulses_distant) "," (p_pulses_distant) _n

// Fruits
file write results "Fruits,Recent," (a_fruits_recent) "," (b_fruits) "," (a_fruits_recent * b_fruits) "," (((a_fruits_recent * b_fruits) / total_recent) * 100) "," (sobel_fruits_recent) "," (p_fruits_recent) _n
file write results "Fruits,Distant," (a_fruits_distant) "," (b_fruits) "," (a_fruits_distant * b_fruits) "," (((a_fruits_distant * b_fruits) / total_distant) * 100) "," (sobel_fruits_distant) "," (p_fruits_distant) _n

// Vegetables
file write results "Vegetables,Recent," (a_vegetables_recent) "," (b_vegetables) "," (a_vegetables_recent * b_vegetables) "," (((a_vegetables_recent * b_vegetables) / total_recent) * 100) "," (sobel_vegetables_recent) "," (p_vegetables_recent) _n
file write results "Vegetables,Distant," (a_vegetables_distant) "," (b_vegetables) "," (a_vegetables_distant * b_vegetables) "," (((a_vegetables_distant * b_vegetables) / total_distant) * 100) "," (sobel_vegetables_distant) "," (p_vegetables_distant) _n

file close results



//Summary of equations 

//First stage
reghdfe hfc_milkdays_clean drought_recent drought_distant  child_sex_male head_some_educ head_sex_male agegroup1 suffered_illness, absorb(time ward) vce(cluster ward)
reghdfe hfc_meatdays_clean drought_recent drought_distant  child_sex_male head_some_educ head_sex_male agegroup1 suffered_illness, absorb(time ward) vce(cluster ward)
reghdfe hfc_graindays_clean drought_recent drought_distant child_sex_male head_some_educ head_sex_male agegroup1 suffered_illness, absorb(time ward) vce(cluster ward)
reghdfe hfc_pulsesnutsdays_clean drought_recent drought_distant child_sex_male head_some_educ head_sex_male agegroup1 suffered_illness, absorb(time ward) vce(cluster ward)
reghdfe hfc_otherfruitsdays_clean drought_recent drought_distant child_sex_male head_some_educ head_sex_male agegroup1 suffered_illness, absorb(time ward) vce(cluster ward)
reghdfe  hfc_othervegdays_clean drought_recent drought_distant child_sex_male head_some_educ head_sex_male agegroup1 suffered_illness, absorb(time ward) vce(cluster ward)

//Mediation 

reghdfe muac_z drought_recent drought_distant   hfc_milkdays_clean child_sex_male head_some_educ head_sex_male agegroup1 suffered_illness, absorb(time ward) vce(cluster ward)
reghdfe muac_z drought_recent drought_distant   hfc_meatdays_clean child_sex_male head_some_educ head_sex_male agegroup1 suffered_illness, absorb(time ward) vce(cluster ward)
reghdfe muac_z drought_recent drought_distant   hfc_graindays_clean child_sex_male head_some_educ head_sex_male agegroup1 suffered_illness, absorb(time ward) vce(cluster ward)
reghdfe muac_z drought_recent drought_distant   hfc_pulsesnutsdays_clean child_sex_male head_some_educ head_sex_male agegroup1 suffered_illness, absorb(time ward) vce(cluster ward)
reghdfe muac_z drought_recent drought_distant   hfc_otherfruitsdays_clean child_sex_male head_some_educ head_sex_male agegroup1 suffered_illness, absorb(time ward) vce(cluster ward)
reghdfe muac_z drought_recent drought_distant   hfc_othervegdays_clean child_sex_male head_some_educ head_sex_male agegroup1 suffered_illness, absorb(time ward) vce(cluster ward)

	
//weights considerations
// Total Effects - Progressive Models
/*
Your drought example:

Without weights: Effect on average ward-month
With child count weights: Effect on average child
Interpretation: "Drought effect on typical child in the population" --that would be the coefficient interpretation.

Why This Matters:
Policy relevance: Saying "drought reduces nutrition for the average child by 0.097 standard deviations" is much more meaningful than "drought reduces average ward-level nutrition by 0.097 standard deviations."
Population inference: Your results now represent effects on children (the units of policy concern) rather than administrative units.
Intuitive interpretation: Stakeholders care about impacts on children, not ward averages.
Updated Language for Your Paper:
Instead of: "Ward-level drought exposure reduces average MUAC z-scores..."
Say: "Drought exposure reduces child MUAC z-scores by 0.097 standard deviations (p<0.10), representing meaningful nutritional impacts on children in drought-affected communities."
You're completely correct - the weighting transforms your interpretation from the administrative unit level (wards) to the individual level (children), making your results much more policy-relevant and intuitive. This is a standard and appropriate approach for aggregated data analysis.
*/

reghdfe muac_z drought_recent drought_distant [fweight=n_households], absorb(time ward) vce(cluster ward)
estimates store muac_model1

reghdfe muac_z drought_recent drought_distant child_sex_male agegroup1 [fweight=n_households], absorb(time ward) vce(cluster ward)
estimates store muac_model2

reghdfe muac_z drought_recent drought_distant child_sex_male agegroup1 head_some_educ head_sex_male [fweight=n_households], absorb(time ward) vce(cluster ward)
estimates store muac_model3

reghdfe muac_z drought_recent drought_distant child_sex_male agegroup1 head_some_educ head_sex_male suffered_illness [fweight=n_households], absorb(time ward) vce(cluster ward)
estimates store muac_model4
//

/*
1. Improve Model Specification
Add more controls to reduce residual variance:
stata// Add rainfall/temperature controls if available
// Add more time controls (month FE, year FE separately)
// Add lagged dependent variable if theoretically justified
// Include ward-specific time trends
Try alternative drought measures:

Standardized Precipitation Index (SPI) if you have rainfall data
Combined NDVI + precipitation indices
Different lag structures (try 2-month vs 3-month windows)

*/


reghdfe muac_z drought_recent drought_distant child_sex_male head_some_educ head_sex_male suffered_illness [fweight=n_households], absorb(time ward) vce(cluster ward)

// =============================================================================
// COMPLETE DROUGHT MEDIATION ANALYSIS - ALL FOODS
// =============================================================================

// Set output directory
// =============================================================================
// 1. TOTAL EFFECTS MODEL
// =============================================================================

// Progressive Total Effects Models
reghdfe muac_z drought_recent drought_distant [fweight=n_households], absorb(time ward) vce(cluster ward)
estimates store muac_model1

reghdfe muac_z drought_recent drought_distant child_sex_male agegroup1 [fweight=n_households], absorb(time ward) vce(cluster ward)
estimates store muac_model2

reghdfe muac_z drought_recent drought_distant child_sex_male agegroup1 head_some_educ head_sex_male [fweight=n_households], absorb(time ward) vce(cluster ward)
estimates store muac_model3

reghdfe muac_z drought_recent drought_distant child_sex_male agegroup1 head_some_educ head_sex_male suffered_illness [fweight=n_households], absorb(time ward) vce(cluster ward)
estimates store muac_model4

// Export Total Effects Table
esttab muac_model1 muac_model2 muac_model3 muac_model4 using "$output/cluster_ward/total_effects.rtf", ///
    replace b(3) se(3) star(* 0.10 ** 0.05 *** 0.01) ///
    keep(drought_recent drought_distant child_sex_male agegroup1 head_some_educ head_sex_male suffered_illness _cons) ///
    order(drought_recent drought_distant child_sex_male agegroup1 head_some_educ head_sex_male suffered_illness _cons) ///
    coeflabels(drought_recent "Recent drought" ///
               drought_distant "Distant drought" ///
               child_sex_male "Child male" ///
               agegroup1 "Younger age group (6-24 months)" ///
               head_some_educ "Head has some education" ///
               head_sex_male "Male household head" ///
               suffered_illness "Child suffered illness" ///
               _cons "Constant") ///
    mtitles("(1)" "(2)" "(3)" "(4)") ///
    title("Total Effects: Drought Timing on Child Nutrition (MUAC z-scores)") ///
    addnotes("" ///
             "Dependent variable: MUAC z-scores" ///
             "" ///
             "Standard errors in parentheses" ///
             "Robust standard errors in parentheses. Time and ward fixed effects included." ///
             "Statistical significance: * p<0.10 , ** p<0.05 and *** p<0.01") ///
    rtf

// =============================================================================
// 2. FIRST-STAGE MODELS (ALL FOODS)
// =============================================================================

// =============================================================================
// FIRST-STAGE MODELS - ALL FOODS (NO LOOPS)
// =============================================================================

// MILK First-Stage Models
reghdfe hfc_milkdays_clean drought_recent drought_distant [fweight=n_households], absorb(time ward) vce(cluster ward)
estimates store milk_first1
reghdfe hfc_milkdays_clean drought_recent drought_distant child_sex_male agegroup1 [fweight=n_households], absorb(time ward) vce(cluster ward)
estimates store milk_first2
reghdfe hfc_milkdays_clean drought_recent drought_distant child_sex_male agegroup1 head_some_educ head_sex_male [fweight=n_households], absorb(time ward) vce(cluster ward)
estimates store milk_first3
reghdfe hfc_milkdays_clean drought_recent drought_distant child_sex_male agegroup1 head_some_educ head_sex_male suffered_illness [fweight=n_households], absorb(time ward) vce(cluster ward)
estimates store milk_first4

// Export Milk First-Stage
esttab milk_first1 milk_first2 milk_first3 milk_first4 using "$output/cluster_ward/milk_firststage.rtf", ///
    replace b(3) se(3) star(* 0.10 ** 0.05 *** 0.01) ///
    keep(drought_recent drought_distant child_sex_male agegroup1 head_some_educ head_sex_male suffered_illness _cons) ///
    order(drought_recent drought_distant child_sex_male agegroup1 head_some_educ head_sex_male suffered_illness _cons) ///
    coeflabels(drought_recent "Recent drought" drought_distant "Distant drought" child_sex_male "Child male" ///
               agegroup1 "Younger age group (6-24 months)" head_some_educ "Head has some education" ///
               head_sex_male "Male household head" suffered_illness "Child suffered illness" _cons "Constant") ///
    mtitles("(1)" "(2)" "(3)" "(4)") ///
    title("First-Stage: Drought Effects on Milk Consumption Days") ///
    addnotes("Dependent variable: Milk consumption days" "" "Standard errors in parentheses" ///
             "Robust standard errors. Time and ward fixed effects included." ///
             "Statistical significance: * p<0.10 , ** p<0.05 and *** p<0.01") rtf

// MEAT First-Stage Models
reghdfe hfc_meatdays_clean drought_recent drought_distant [fweight=n_households], absorb(time ward) vce(cluster ward)
estimates store meat_first1
reghdfe hfc_meatdays_clean drought_recent drought_distant child_sex_male agegroup1 [fweight=n_households], absorb(time ward) vce(cluster ward)
estimates store meat_first2
reghdfe hfc_meatdays_clean drought_recent drought_distant child_sex_male agegroup1 head_some_educ head_sex_male [fweight=n_households], absorb(time ward) vce(cluster ward)
estimates store meat_first3
reghdfe hfc_meatdays_clean drought_recent drought_distant child_sex_male agegroup1 head_some_educ head_sex_male suffered_illness [fweight=n_households], absorb(time ward) vce(cluster ward)
estimates store meat_first4

// Export Meat First-Stage
esttab meat_first1 meat_first2 meat_first3 meat_first4 using "$output/cluster_ward/meat_firststage.rtf", ///
    replace b(3) se(3) star(* 0.10 ** 0.05 *** 0.01) ///
    keep(drought_recent drought_distant child_sex_male agegroup1 head_some_educ head_sex_male suffered_illness _cons) ///
    order(drought_recent drought_distant child_sex_male agegroup1 head_some_educ head_sex_male suffered_illness _cons) ///
    coeflabels(drought_recent "Recent drought" drought_distant "Distant drought" child_sex_male "Child male" ///
               agegroup1 "Younger age group (6-24 months)" head_some_educ "Head has some education" ///
               head_sex_male "Male household head" suffered_illness "Child suffered illness" _cons "Constant") ///
    mtitles("(1)" "(2)" "(3)" "(4)") ///
    title("First-Stage: Drought Effects on Meat Consumption Days") ///
    addnotes("Dependent variable: Meat consumption days" "" "Standard errors in parentheses" ///
             "Robust standard errors. Time and ward fixed effects included." ///
             "Statistical significance: * p<0.10 , ** p<0.05 and *** p<0.01") rtf

// GRAINS First-Stage Models
reghdfe hfc_graindays_clean drought_recent drought_distant [fweight=n_households], absorb(time ward) vce(cluster ward)
estimates store grains_first1
reghdfe hfc_graindays_clean drought_recent drought_distant child_sex_male agegroup1 [fweight=n_households], absorb(time ward) vce(cluster ward)
estimates store grains_first2
reghdfe hfc_graindays_clean drought_recent drought_distant child_sex_male agegroup1 head_some_educ head_sex_male [fweight=n_households], absorb(time ward) vce(cluster ward)
estimates store grains_first3
reghdfe hfc_graindays_clean drought_recent drought_distant child_sex_male agegroup1 head_some_educ head_sex_male suffered_illness [fweight=n_households], absorb(time ward) vce(cluster ward)
estimates store grains_first4

// Export Grains First-Stage
esttab grains_first1 grains_first2 grains_first3 grains_first4 using "$output/cluster_ward/grains_firststage.rtf", ///
    replace b(3) se(3) star(* 0.10 ** 0.05 *** 0.01) ///
    keep(drought_recent drought_distant child_sex_male agegroup1 head_some_educ head_sex_male suffered_illness _cons) ///
    order(drought_recent drought_distant child_sex_male agegroup1 head_some_educ head_sex_male suffered_illness _cons) ///
    coeflabels(drought_recent "Recent drought" drought_distant "Distant drought" child_sex_male "Child male" ///
               agegroup1 "Younger age group (6-24 months)" head_some_educ "Head has some education" ///
               head_sex_male "Male household head" suffered_illness "Child suffered illness" _cons "Constant") ///
    mtitles("(1)" "(2)" "(3)" "(4)") ///
    title("First-Stage: Drought Effects on Grains Consumption Days") ///
    addnotes("Dependent variable: Grains consumption days" "" "Standard errors in parentheses" ///
             "Robust standard errors. Time and ward fixed effects included." ///
             "Statistical significance: * p<0.10 , ** p<0.05 and *** p<0.01") rtf

// PULSES/NUTS First-Stage Models
reghdfe hfc_pulsesnutsdays_clean drought_recent drought_distant [fweight=n_households], absorb(time ward) vce(cluster ward)
estimates store pulses_first1
reghdfe hfc_pulsesnutsdays_clean drought_recent drought_distant child_sex_male agegroup1 [fweight=n_households], absorb(time ward) vce(cluster ward)
estimates store pulses_first2
reghdfe hfc_pulsesnutsdays_clean drought_recent drought_distant child_sex_male agegroup1 head_some_educ head_sex_male [fweight=n_households], absorb(time ward) vce(cluster ward)
estimates store pulses_first3
reghdfe hfc_pulsesnutsdays_clean drought_recent drought_distant child_sex_male agegroup1 head_some_educ head_sex_male suffered_illness [fweight=n_households], absorb(time ward) vce(cluster ward)
estimates store pulses_first4

// Export Pulses First-Stage
esttab pulses_first1 pulses_first2 pulses_first3 pulses_first4 using "$output/cluster_ward/pulses_firststage.rtf", ///
    replace b(3) se(3) star(* 0.10 ** 0.05 *** 0.01) ///
    keep(drought_recent drought_distant child_sex_male agegroup1 head_some_educ head_sex_male suffered_illness _cons) ///
    order(drought_recent drought_distant child_sex_male agegroup1 head_some_educ head_sex_male suffered_illness _cons) ///
    coeflabels(drought_recent "Recent drought" drought_distant "Distant drought" child_sex_male "Child male" ///
               agegroup1 "Younger age group (6-24 months)" head_some_educ "Head has some education" ///
               head_sex_male "Male household head" suffered_illness "Child suffered illness" _cons "Constant") ///
    mtitles("(1)" "(2)" "(3)" "(4)") ///
    title("First-Stage: Drought Effects on Pulses/Nuts Consumption Days") ///
    addnotes("Dependent variable: Pulses/nuts consumption days" "" "Standard errors in parentheses" ///
             "Robust standard errors. Time and ward fixed effects included." ///
             "Statistical significance: * p<0.10 , ** p<0.05 and *** p<0.01") rtf

// FRUITS First-Stage Models
reghdfe hfc_otherfruitsdays_clean drought_recent drought_distant [fweight=n_households], absorb(time ward) vce(cluster ward)
estimates store fruits_first1
reghdfe hfc_otherfruitsdays_clean drought_recent drought_distant child_sex_male agegroup1 [fweight=n_households], absorb(time ward) vce(cluster ward)
estimates store fruits_first2
reghdfe hfc_otherfruitsdays_clean drought_recent drought_distant child_sex_male agegroup1 head_some_educ head_sex_male [fweight=n_households], absorb(time ward) vce(cluster ward)
estimates store fruits_first3
reghdfe hfc_otherfruitsdays_clean drought_recent drought_distant child_sex_male agegroup1 head_some_educ head_sex_male suffered_illness [fweight=n_households], absorb(time ward) vce(cluster ward)
estimates store fruits_first4

// Export Fruits First-Stage
esttab fruits_first1 fruits_first2 fruits_first3 fruits_first4 using "$output/cluster_ward/fruits_firststage.rtf", ///
    replace b(3) se(3) star(* 0.10 ** 0.05 *** 0.01) ///
    keep(drought_recent drought_distant child_sex_male agegroup1 head_some_educ head_sex_male suffered_illness _cons) ///
    order(drought_recent drought_distant child_sex_male agegroup1 head_some_educ head_sex_male suffered_illness _cons) ///
    coeflabels(drought_recent "Recent drought" drought_distant "Distant drought" child_sex_male "Child male" ///
               agegroup1 "Younger age group (6-24 months)" head_some_educ "Head has some education" ///
               head_sex_male "Male household head" suffered_illness "Child suffered illness" _cons "Constant") ///
    mtitles("(1)" "(2)" "(3)" "(4)") ///
    title("First-Stage: Drought Effects on Other Fruits Consumption Days") ///
    addnotes("Dependent variable: Other fruits consumption days" "" "Standard errors in parentheses" ///
             "Robust standard errors. Time and ward fixed effects included." ///
             "Statistical significance: * p<0.10 , ** p<0.05 and *** p<0.01") rtf

// VEGETABLES First-Stage Models
reghdfe hfc_othervegdays_clean drought_recent drought_distant [fweight=n_households], absorb(time ward) vce(cluster ward)
estimates store vegetables_first1
reghdfe hfc_othervegdays_clean drought_recent drought_distant child_sex_male agegroup1 [fweight=n_households], absorb(time ward) vce(cluster ward)
estimates store vegetables_first2
reghdfe hfc_othervegdays_clean drought_recent drought_distant child_sex_male agegroup1 head_some_educ head_sex_male [fweight=n_households], absorb(time ward) vce(cluster ward)
estimates store vegetables_first3
reghdfe hfc_othervegdays_clean drought_recent drought_distant child_sex_male agegroup1 head_some_educ head_sex_male suffered_illness [fweight=n_households], absorb(time ward) vce(cluster ward)
estimates store vegetables_first4

// Export Vegetables First-Stage
esttab vegetables_first1 vegetables_first2 vegetables_first3 vegetables_first4 using "$output/cluster_ward/vegetables_firststage.rtf", ///
    replace b(3) se(3) star(* 0.10 ** 0.05 *** 0.01) ///
    keep(drought_recent drought_distant child_sex_male agegroup1 head_some_educ head_sex_male suffered_illness _cons) ///
    order(drought_recent drought_distant child_sex_male agegroup1 head_some_educ head_sex_male suffered_illness _cons) ///
    coeflabels(drought_recent "Recent drought" drought_distant "Distant drought" child_sex_male "Child male" ///
               agegroup1 "Younger age group (6-24 months)" head_some_educ "Head has some education" ///
               head_sex_male "Male household head" suffered_illness "Child suffered illness" _cons "Constant") ///
    mtitles("(1)" "(2)" "(3)" "(4)") ///
    title("First-Stage: Drought Effects on Other Vegetables Consumption Days") ///
    addnotes("Dependent variable: Other vegetables consumption days" "" "Standard errors in parentheses" ///
             "Robust standard errors. Time and ward fixed effects included." ///
             "Statistical significance: * p<0.10 , ** p<0.05 and *** p<0.01") rtf
// =============================================================================
// MEDIATION MODELS - ALL FOODS (NO LOOPS)
// =============================================================================

// MILK Mediation Models
reghdfe muac_z drought_recent drought_distant hfc_milkdays_clean [fweight=n_households], absorb(time ward) vce(cluster ward)
estimates store milk_med1
reghdfe muac_z drought_recent drought_distant hfc_milkdays_clean child_sex_male agegroup1 [fweight=n_households], absorb(time ward) vce(cluster ward)
estimates store milk_med2
reghdfe muac_z drought_recent drought_distant hfc_milkdays_clean child_sex_male agegroup1 head_some_educ head_sex_male [fweight=n_households], absorb(time ward) vce(cluster ward)
estimates store milk_med3
reghdfe muac_z drought_recent drought_distant hfc_milkdays_clean child_sex_male agegroup1 head_some_educ head_sex_male suffered_illness [fweight=n_households], absorb(time ward) vce(robust)
estimates store milk_med4

// Export Milk Mediation
esttab milk_med1 milk_med2 milk_med3 milk_med4 using "$output/cluster_ward/milk_mediation.rtf", ///
    replace b(3) se(3) star(* 0.10 ** 0.05 *** 0.01) ///
    keep(drought_recent drought_distant hfc_milkdays_clean child_sex_male agegroup1 head_some_educ head_sex_male suffered_illness _cons) ///
    order(drought_recent drought_distant hfc_milkdays_clean child_sex_male agegroup1 head_some_educ head_sex_male suffered_illness _cons) ///
    coeflabels(drought_recent "Recent drought" drought_distant "Distant drought" hfc_milkdays_clean "Milk consumption days" ///
               child_sex_male "Child male" agegroup1 "Younger age group (6-24 months)" head_some_educ "Head has some education" ///
               head_sex_male "Male household head" suffered_illness "Child suffered illness" _cons "Constant") ///
    mtitles("(1)" "(2)" "(3)" "(4)") ///
    title("Mediation Model: Drought Effects on Child Nutrition via Milk Consumption") ///
    addnotes("Dependent variable: MUAC z-scores" "" "Standard errors in parentheses" ///
             "Robust standard errors. Time and ward fixed effects included." ///
             "Statistical significance: * p<0.10 , ** p<0.05 and *** p<0.01") rtf

// MEAT Mediation Models
reghdfe muac_z drought_recent drought_distant hfc_meatdays_clean [fweight=n_households], absorb(time ward) vce(cluster ward)
estimates store meat_med1
reghdfe muac_z drought_recent drought_distant hfc_meatdays_clean child_sex_male agegroup1 [fweight=n_households], absorb(time ward) vce(cluster ward)
estimates store meat_med2
reghdfe muac_z drought_recent drought_distant hfc_meatdays_clean child_sex_male agegroup1 head_some_educ head_sex_male [fweight=n_households], absorb(time ward) vce(cluster ward)
estimates store meat_med3
reghdfe muac_z drought_recent drought_distant hfc_meatdays_clean child_sex_male agegroup1 head_some_educ head_sex_male suffered_illness [fweight=n_households], absorb(time ward) vce(cluster ward)
estimates store meat_med4

// Export Meat Mediation
esttab meat_med1 meat_med2 meat_med3 meat_med4 using "$output/cluster_ward/meat_mediation.rtf", ///
    replace b(3) se(3) star(* 0.10 ** 0.05 *** 0.01) ///
    keep(drought_recent drought_distant hfc_meatdays_clean child_sex_male agegroup1 head_some_educ head_sex_male suffered_illness _cons) ///
    order(drought_recent drought_distant hfc_meatdays_clean child_sex_male agegroup1 head_some_educ head_sex_male suffered_illness _cons) ///
    coeflabels(drought_recent "Recent drought" drought_distant "Distant drought" hfc_meatdays_clean "Meat consumption days" ///
               child_sex_male "Child male" agegroup1 "Younger age group (6-24 months)" head_some_educ "Head has some education" ///
               head_sex_male "Male household head" suffered_illness "Child suffered illness" _cons "Constant") ///
    mtitles("(1)" "(2)" "(3)" "(4)") ///
    title("Mediation Model: Drought Effects on Child Nutrition via Meat Consumption") ///
    addnotes("Dependent variable: MUAC z-scores" "" "Standard errors in parentheses" ///
             "Robust standard errors. Time and ward fixed effects included." ///
             "Statistical significance: * p<0.10 , ** p<0.05 and *** p<0.01") rtf

// GRAINS Mediation Models
reghdfe muac_z drought_recent drought_distant hfc_graindays_clean [fweight=n_households], absorb(time ward) vce(cluster ward)
estimates store grains_med1
reghdfe muac_z drought_recent drought_distant hfc_graindays_clean child_sex_male agegroup1 [fweight=n_households], absorb(time ward) vce(cluster ward)
estimates store grains_med2
reghdfe muac_z drought_recent drought_distant hfc_graindays_clean child_sex_male agegroup1 head_some_educ head_sex_male [fweight=n_households], absorb(time ward) vce(cluster ward)
estimates store grains_med3
reghdfe muac_z drought_recent drought_distant hfc_graindays_clean child_sex_male agegroup1 head_some_educ head_sex_male suffered_illness [fweight=n_households], absorb(time ward) vce(cluster ward)
estimates store grains_med4

// Export Grains Mediation
esttab grains_med1 grains_med2 grains_med3 grains_med4 using "$output/cluster_ward/grains_mediation.rtf", ///
    replace b(3) se(3) star(* 0.10 ** 0.05 *** 0.01) ///
    keep(drought_recent drought_distant hfc_graindays_clean child_sex_male agegroup1 head_some_educ head_sex_male suffered_illness _cons) ///
    order(drought_recent drought_distant hfc_graindays_clean child_sex_male agegroup1 head_some_educ head_sex_male suffered_illness _cons) ///
    coeflabels(drought_recent "Recent drought" drought_distant "Distant drought" hfc_graindays_clean "Grains consumption days" ///
               child_sex_male "Child male" agegroup1 "Younger age group (6-24 months)" head_some_educ "Head has some education" ///
               head_sex_male "Male household head" suffered_illness "Child suffered illness" _cons "Constant") ///
    mtitles("(1)" "(2)" "(3)" "(4)") ///
    title("Mediation Model: Drought Effects on Child Nutrition via Grains Consumption") ///
    addnotes("Dependent variable: MUAC z-scores" "" "Standard errors in parentheses" ///
             "Robust standard errors. Time and ward fixed effects included." ///
             "Statistical significance: * p<0.10 , ** p<0.05 and *** p<0.01") rtf

// PULSES/NUTS Mediation Models
reghdfe muac_z drought_recent drought_distant hfc_pulsesnutsdays_clean [fweight=n_households], absorb(time ward) vce(cluster ward)
estimates store pulses_med1
reghdfe muac_z drought_recent drought_distant hfc_pulsesnutsdays_clean child_sex_male agegroup1 [fweight=n_households], absorb(time ward) vce(cluster ward)
estimates store pulses_med2
reghdfe muac_z drought_recent drought_distant hfc_pulsesnutsdays_clean child_sex_male agegroup1 head_some_educ head_sex_male [fweight=n_households], absorb(time ward) vce(cluster ward)
estimates store pulses_med3
reghdfe muac_z drought_recent drought_distant hfc_pulsesnutsdays_clean child_sex_male agegroup1 head_some_educ head_sex_male suffered_illness [fweight=n_households], absorb(time ward) vce(cluster ward)
estimates store pulses_med4

// Export Pulses Mediation
esttab pulses_med1 pulses_med2 pulses_med3 pulses_med4 using "$output/cluster_ward/pulses_mediation.rtf", ///
    replace b(3) se(3) star(* 0.10 ** 0.05 *** 0.01) ///
    keep(drought_recent drought_distant hfc_pulsesnutsdays_clean child_sex_male agegroup1 head_some_educ head_sex_male suffered_illness _cons) ///
    order(drought_recent drought_distant hfc_pulsesnutsdays_clean child_sex_male agegroup1 head_some_educ head_sex_male suffered_illness _cons) ///
    coeflabels(drought_recent "Recent drought" drought_distant "Distant drought" hfc_pulsesnutsdays_clean "Pulses/nuts consumption days" ///
               child_sex_male "Child male" agegroup1 "Younger age group (6-24 months)" head_some_educ "Head has some education" ///
               head_sex_male "Male household head" suffered_illness "Child suffered illness" _cons "Constant") ///
    mtitles("(1)" "(2)" "(3)" "(4)") ///
    title("Mediation Model: Drought Effects on Child Nutrition via Pulses/Nuts Consumption") ///
    addnotes("Dependent variable: MUAC z-scores" "" "Standard errors in parentheses" ///
             "Robust standard errors. Time and ward fixed effects included." ///
             "Statistical significance: * p<0.10 , ** p<0.05 and *** p<0.01") rtf

// FRUITS Mediation Models
reghdfe muac_z drought_recent drought_distant hfc_otherfruitsdays_clean [fweight=n_households], absorb(time ward) vce(cluster ward)
estimates store fruits_med1
reghdfe muac_z drought_recent drought_distant hfc_otherfruitsdays_clean child_sex_male agegroup1 [fweight=n_households], absorb(time ward) vce(cluster ward)
estimates store fruits_med2
reghdfe muac_z drought_recent drought_distant hfc_otherfruitsdays_clean child_sex_male agegroup1 head_some_educ head_sex_male [fweight=n_households], absorb(time ward) vce(cluster ward)
estimates store fruits_med3
reghdfe muac_z drought_recent drought_distant hfc_otherfruitsdays_clean child_sex_male agegroup1 head_some_educ head_sex_male suffered_illness [fweight=n_households], absorb(time ward) vce(cluster ward)
estimates store fruits_med4

// Export Fruits Mediation
esttab fruits_med1 fruits_med2 fruits_med3 fruits_med4 using "$output/cluster_ward/fruits_mediation.rtf", ///
    replace b(3) se(3) star(* 0.10 ** 0.05 *** 0.01) ///
    keep(drought_recent drought_distant hfc_otherfruitsdays_clean child_sex_male agegroup1 head_some_educ head_sex_male suffered_illness _cons) ///
    order(drought_recent drought_distant hfc_otherfruitsdays_clean child_sex_male agegroup1 head_some_educ head_sex_male suffered_illness _cons) ///
    coeflabels(drought_recent "Recent drought" drought_distant "Distant drought" hfc_otherfruitsdays_clean "Other fruits consumption days" ///
               child_sex_male "Child male" agegroup1 "Younger age group (6-24 months)" head_some_educ "Head has some education" ///
               head_sex_male "Male household head" suffered_illness "Child suffered illness" _cons "Constant") ///
    mtitles("(1)" "(2)" "(3)" "(4)") ///
    title("Mediation Model: Drought Effects on Child Nutrition via Other Fruits Consumption") ///
    addnotes("Dependent variable: MUAC z-scores" "" "Standard errors in parentheses" ///
             "Robust standard errors. Time and ward fixed effects included." ///
             "Statistical significance: * p<0.10 , ** p<0.05 and *** p<0.01") rtf

// VEGETABLES Mediation Models
reghdfe muac_z drought_recent drought_distant hfc_othervegdays_clean [fweight=n_households], absorb(time ward) vce(cluster ward)
estimates store vegetables_med1
reghdfe muac_z drought_recent drought_distant hfc_othervegdays_clean child_sex_male agegroup1 [fweight=n_households], absorb(time ward) vce(cluster ward)
estimates store vegetables_med2
reghdfe muac_z drought_recent drought_distant hfc_othervegdays_clean child_sex_male agegroup1 head_some_educ head_sex_male [fweight=n_households], absorb(time ward) vce(cluster ward)
estimates store vegetables_med3
reghdfe muac_z drought_recent drought_distant hfc_othervegdays_clean child_sex_male agegroup1 head_some_educ head_sex_male suffered_illness [fweight=n_households], absorb(time ward) vce(cluster ward)
estimates store vegetables_med4

// Export Vegetables Mediation
esttab vegetables_med1 vegetables_med2 vegetables_med3 vegetables_med4 using "$output/cluster_ward/vegetables_mediation.rtf", ///
    replace b(3) se(3) star(* 0.10 ** 0.05 *** 0.01) ///
    keep(drought_recent drought_distant hfc_othervegdays_clean child_sex_male agegroup1 head_some_educ head_sex_male suffered_illness _cons) ///
    order(drought_recent drought_distant hfc_othervegdays_clean child_sex_male agegroup1 head_some_educ head_sex_male suffered_illness _cons) ///
    coeflabels(drought_recent "Recent drought" drought_distant "Distant drought" hfc_othervegdays_clean "Other vegetables consumption days" ///
               child_sex_male "Child male" agegroup1 "Younger age group (6-24 months)" head_some_educ "Head has some education" ///
               head_sex_male "Male household head" suffered_illness "Child suffered illness" _cons "Constant") ///
    mtitles("(1)" "(2)" "(3)" "(4)") ///
    title("Mediation Model: Drought Effects on Child Nutrition via Other Vegetables Consumption") ///
    addnotes("Dependent variable: MUAC z-scores" "" "Standard errors in parentheses" ///
             "Robust standard errors. Time and ward fixed effects included." ///
             "Statistical significance: * p<0.10 , ** p<0.05 and *** p<0.01") rtf


// =============================================================================
// 4. MEDIATION CALCULATIONS WITH WEIGHTED COEFFICIENTS
// =============================================================================

// Define coefficients from weighted models (final specification - column 4)
// MILK
scalar a_milk_recent = -0.0009201
scalar a_milk_distant = -0.6932779
scalar se_a_milk_recent = 0.0317118
scalar se_a_milk_distant = 0.0328673
scalar b_milk = 0.0167545
scalar se_b_milk = 0.0010426

// MEAT
scalar a_meat_recent = -0.0694159
scalar a_meat_distant = -0.036364
scalar se_a_meat_recent = 0.0124639
scalar se_a_meat_distant = 0.0120509
scalar b_meat = 0.0383781
scalar se_b_meat = 0.0025659

// GRAINS
scalar a_grains_recent = -0.2833056
scalar a_grains_distant = -0.2828582
scalar se_a_grains_recent = 0.0246545
scalar se_a_grains_distant = 0.0255683
scalar b_grains = 0.0190474
scalar se_b_grains = 0.0012109

// PULSES/NUTS
scalar a_pulses_recent = -0.4777422
scalar a_pulses_distant = -0.2139427
scalar se_a_pulses_recent = 0.0236298
scalar se_a_pulses_distant = 0.0254675
scalar b_pulses = 0.0506314
scalar se_b_pulses = 0.0014739

// FRUITS
scalar a_fruits_recent = 0.0206551
scalar a_fruits_distant = 0.0491456
scalar se_a_fruits_recent = 0.0068005
scalar se_a_fruits_distant = 0.0065808
scalar b_fruits = 0.0767997
scalar se_b_fruits = 0.0051564

// VEGETABLES
scalar a_vegetables_recent = -0.0831692
scalar a_vegetables_distant = 0.0062504
scalar se_a_vegetables_recent = 0.0183039
scalar se_a_vegetables_distant = 0.0186111
scalar b_vegetables = 0.0425738
scalar se_b_vegetables = 0.0018046

// Total effects (from weighted total effects model)
scalar total_recent = -0.0930909
scalar total_distant = -0.0824264

// Calculate Sobel tests for all pathways
// MILK
scalar sobel_milk_recent = (a_milk_recent * b_milk) / sqrt((b_milk^2 * se_a_milk_recent^2) + (a_milk_recent^2 * se_b_milk^2))
scalar sobel_milk_distant = (a_milk_distant * b_milk) / sqrt((b_milk^2 * se_a_milk_distant^2) + (a_milk_distant^2 * se_b_milk^2))
scalar p_milk_recent = 2 * (1 - normal(abs(sobel_milk_recent)))
scalar p_milk_distant = 2 * (1 - normal(abs(sobel_milk_distant)))

// MEAT
scalar sobel_meat_recent = (a_meat_recent * b_meat) / sqrt((b_meat^2 * se_a_meat_recent^2) + (a_meat_recent^2 * se_b_meat^2))
scalar sobel_meat_distant = (a_meat_distant * b_meat) / sqrt((b_meat^2 * se_a_meat_distant^2) + (a_meat_distant^2 * se_b_meat^2))
scalar p_meat_recent = 2 * (1 - normal(abs(sobel_meat_recent)))
scalar p_meat_distant = 2 * (1 - normal(abs(sobel_meat_distant)))

// GRAINS
scalar sobel_grains_recent = (a_grains_recent * b_grains) / sqrt((b_grains^2 * se_a_grains_recent^2) + (a_grains_recent^2 * se_b_grains^2))
scalar sobel_grains_distant = (a_grains_distant * b_grains) / sqrt((b_grains^2 * se_a_grains_distant^2) + (a_grains_distant^2 * se_b_grains^2))
scalar p_grains_recent = 2 * (1 - normal(abs(sobel_grains_recent)))
scalar p_grains_distant = 2 * (1 - normal(abs(sobel_grains_distant)))

// PULSES/NUTS
scalar sobel_pulses_recent = (a_pulses_recent * b_pulses) / sqrt((b_pulses^2 * se_a_pulses_recent^2) + (a_pulses_recent^2 * se_b_pulses^2))
scalar sobel_pulses_distant = (a_pulses_distant * b_pulses) / sqrt((b_pulses^2 * se_a_pulses_distant^2) + (a_pulses_distant^2 * se_b_pulses^2))
scalar p_pulses_recent = 2 * (1 - normal(abs(sobel_pulses_recent)))
scalar p_pulses_distant = 2 * (1 - normal(abs(sobel_pulses_distant)))

// FRUITS
scalar sobel_fruits_recent = (a_fruits_recent * b_fruits) / sqrt((b_fruits^2 * se_a_fruits_recent^2) + (a_fruits_recent^2 * se_b_fruits^2))
scalar sobel_fruits_distant = (a_fruits_distant * b_fruits) / sqrt((b_fruits^2 * se_a_fruits_distant^2) + (a_fruits_distant^2 * se_b_fruits^2))
scalar p_fruits_recent = 2 * (1 - normal(abs(sobel_fruits_recent)))
scalar p_fruits_distant = 2 * (1 - normal(abs(sobel_fruits_distant)))

// VEGETABLES
scalar sobel_vegetables_recent = (a_vegetables_recent * b_vegetables) / sqrt((b_vegetables^2 * se_a_vegetables_recent^2) + (a_vegetables_recent^2 * se_b_vegetables^2))
scalar sobel_vegetables_distant = (a_vegetables_distant * b_vegetables) / sqrt((b_vegetables^2 * se_a_vegetables_distant^2) + (a_vegetables_distant^2 * se_b_vegetables^2))
scalar p_vegetables_recent = 2 * (1 - normal(abs(sobel_vegetables_recent)))
scalar p_vegetables_distant = 2 * (1 - normal(abs(sobel_vegetables_distant)))

// =============================================================================
// 5. EXPORT MEDIATION RESULTS TO CSV (CORRECTED)
// =============================================================================
capture file close results
file open results using "$output/cluster_ward/mediation_results_weighted.csv", write replace
file write results "Food,Drought_Type,First_Stage_Coef,Mediator_Coef,Indirect_Effect,Percent_Mediation,Sobel_Z,P_Value,Significant" _n

// Export all pathways - calculate significance indicators first
local milk_recent_sig = cond(p_milk_recent < 0.05, "Yes", "No")
local milk_distant_sig = cond(p_milk_distant < 0.05, "Yes", "No")
local meat_recent_sig = cond(p_meat_recent < 0.05, "Yes", "No")
local meat_distant_sig = cond(p_meat_distant < 0.05, "Yes", "No")
local grains_recent_sig = cond(p_grains_recent < 0.05, "Yes", "No")
local grains_distant_sig = cond(p_grains_distant < 0.05, "Yes", "No")
local pulses_recent_sig = cond(p_pulses_recent < 0.05, "Yes", "No")
local pulses_distant_sig = cond(p_pulses_distant < 0.05, "Yes", "No")
local fruits_recent_sig = cond(p_fruits_recent < 0.05, "Yes", "No")
local fruits_distant_sig = cond(p_fruits_distant < 0.05, "Yes", "No")
local vegetables_recent_sig = cond(p_vegetables_recent < 0.05, "Yes", "No")
local vegetables_distant_sig = cond(p_vegetables_distant < 0.05, "Yes", "No")

// Write results
file write results "Milk,Recent," (a_milk_recent) "," (b_milk) "," (a_milk_recent * b_milk) "," (((a_milk_recent * b_milk) / total_recent) * 100) "," (sobel_milk_recent) "," (p_milk_recent) ",`milk_recent_sig'" _n
file write results "Milk,Distant," (a_milk_distant) "," (b_milk) "," (a_milk_distant * b_milk) "," (((a_milk_distant * b_milk) / total_distant) * 100) "," (sobel_milk_distant) "," (p_milk_distant) ",`milk_distant_sig'" _n

file write results "Meat,Recent," (a_meat_recent) "," (b_meat) "," (a_meat_recent * b_meat) "," (((a_meat_recent * b_meat) / total_recent) * 100) "," (sobel_meat_recent) "," (p_meat_recent) ",`meat_recent_sig'" _n
file write results "Meat,Distant," (a_meat_distant) "," (b_meat) "," (a_meat_distant * b_meat) "," (((a_meat_distant * b_meat) / total_distant) * 100) "," (sobel_meat_distant) "," (p_meat_distant) ",`meat_distant_sig'" _n

file write results "Grains,Recent," (a_grains_recent) "," (b_grains) "," (a_grains_recent * b_grains) "," (((a_grains_recent * b_grains) / total_recent) * 100) "," (sobel_grains_recent) "," (p_grains_recent) ",`grains_recent_sig'" _n
file write results "Grains,Distant," (a_grains_distant) "," (b_grains) "," (a_grains_distant * b_grains) "," (((a_grains_distant * b_grains) / total_distant) * 100) "," (sobel_grains_distant) "," (p_grains_distant) ",`grains_distant_sig'" _n

file write results "Pulses_Nuts,Recent," (a_pulses_recent) "," (b_pulses) "," (a_pulses_recent * b_pulses) "," (((a_pulses_recent * b_pulses) / total_recent) * 100) "," (sobel_pulses_recent) "," (p_pulses_recent) ",`pulses_recent_sig'" _n
file write results "Pulses_Nuts,Distant," (a_pulses_distant) "," (b_pulses) "," (a_pulses_distant * b_pulses) "," (((a_pulses_distant * b_pulses) / total_distant) * 100) "," (sobel_pulses_distant) "," (p_pulses_distant) ",`pulses_distant_sig'" _n

file write results "Fruits,Recent," (a_fruits_recent) "," (b_fruits) "," (a_fruits_recent * b_fruits) "," (((a_fruits_recent * b_fruits) / total_recent) * 100) "," (sobel_fruits_recent) "," (p_fruits_recent) ",`fruits_recent_sig'" _n
file write results "Fruits,Distant," (a_fruits_distant) "," (b_fruits) "," (a_fruits_distant * b_fruits) "," (((a_fruits_distant * b_fruits) / total_distant) * 100) "," (sobel_fruits_distant) "," (p_fruits_distant) ",`fruits_distant_sig'" _n

file write results "Vegetables,Recent," (a_vegetables_recent) "," (b_vegetables) "," (a_vegetables_recent * b_vegetables) "," (((a_vegetables_recent * b_vegetables) / total_recent) * 100) "," (sobel_vegetables_recent) "," (p_vegetables_recent) ",`vegetables_recent_sig'" _n
file write results "Vegetables,Distant," (a_vegetables_distant) "," (b_vegetables) "," (a_vegetables_distant * b_vegetables) "," (((a_vegetables_distant * b_vegetables) / total_distant) * 100) "," (sobel_vegetables_distant) "," (p_vegetables_distant) ",`vegetables_distant_sig'" _n

file close results

// =============================================================================
// 6. DISPLAY RESULTS SUMMARY
// =============================================================================

display "=========================================="
display "MEDIATION ANALYSIS COMPLETE"
display "=========================================="
display ""
display "Files generated:"
display "1. Total effects: total_effects.rtf"
display "2. First-stage tables: [food]_firststage.rtf for each food"
display "3. Mediation tables: [food]_mediation.rtf for each food"
display "4. Mediation summary: mediation_results.csv"
display ""
display "Significant pathways (p<0.05):"
if p_milk_distant < 0.05 {
    display "✓ Distant drought → Milk: " %4.1f (((a_milk_distant * b_milk) / total_distant) * 100) "% mediation"
}
if p_meat_recent < 0.05 {
    display "✓ Recent drought → Meat: " %4.1f (((a_meat_recent * b_meat) / total_recent) * 100) "% mediation"
}
if p_meat_distant < 0.05 {
    display "✓ Distant drought → Meat: " %4.1f (((a_meat_distant * b_meat) / total_distant) * 100) "% mediation"
}
if p_grains_recent < 0.05 {
    display "✓ Recent drought → Grains: " %4.1f (((a_grains_recent * b_grains) / total_recent) * 100) "% mediation"
}
if p_grains_distant < 0.05 {
    display "✓ Distant drought → Grains: " %4.1f (((a_grains_distant * b_grains) / total_distant) * 100) "% mediation"
}
if p_pulses_recent < 0.05 {
    display "✓ Recent drought -> Pulses/Nuts: " %4.1f (((a_pulses_recent * b_pulses) / total_recent) * 100) "% mediation"
}
if p_pulses_distant < 0.05 {
    display "✓ Distant drought → Pulses/Nuts: " %4.1f (((a_pulses_distant * b_pulses) / total_distant) * 100) "% mediation"
}
if p_vegetables_recent < 0.05 {
    display "✓ Recent drought → Vegetables: " %4.1f (((a_vegetables_recent * b_vegetables) / total_recent) * 100) "% mediation"
}

// Calculate total mediation
scalar total_mediation_recent = 0
scalar total_mediation_distant = 0

if p_meat_recent < 0.05 scalar total_mediation_recent = total_mediation_recent + (((a_meat_recent * b_meat) / total_recent) * 100)
if p_grains_recent < 0.05 scalar total_mediation_recent = total_mediation_recent + (((a_grains_recent * b_grains) / total_recent) * 100)
if p_pulses_recent < 0.05 scalar total_mediation_recent = total_mediation_recent + (((a_pulses_recent * b_pulses) / total_recent) * 100)
if p_vegetables_recent < 0.05 scalar total_mediation_recent = total_mediation_recent + (((a_vegetables_recent * b_vegetables) / total_recent) * 100)

if p_milk_distant < 0.05 scalar total_mediation_distant = total_mediation_distant + (((a_milk_distant * b_milk) / total_distant) * 100)
if p_meat_distant < 0.05 scalar total_mediation_distant = total_mediation_distant + (((a_meat_distant * b_meat) / total_distant) * 100)
if p_grains_distant < 0.05 scalar total_mediation_distant = total_mediation_distant + (((a_grains_distant * b_grains) / total_distant) * 100)
if p_pulses_distant < 0.05 scalar total_mediation_distant = total_mediation_distant + (((a_pulses_distant * b_pulses) / total_distant) * 100)

display ""
display "TOTAL MEDIATION:"
display "Recent drought: " %4.1f total_mediation_recent "%"
display "Distant drought: " %4.1f total_mediation_distant "%"
display "Overall average: " %4.1f ((total_mediation_recent + total_mediation_distant) / 2) "%"

//Meat



//Pulses/Nuts

// Repeat for other foods (meat, pulses, grains, fruits, vegetables)
// [Similar esttab commands for each food category]


