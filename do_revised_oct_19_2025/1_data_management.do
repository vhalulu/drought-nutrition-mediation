
//1. Organizing 2020-2024

*Import files in hha and convert all to dta then appeand them to master


//START with organizing merging 2020_2024 HHA

cd "$intermediate/hha_by_year/2020_2024"

local myfiles : dir "." files "*.xlsx"

foreach file of local myfiles {
    local filename = subinstr("`file'", ".xlsx", "", .)
    
    // Import from the "HHA" sheet
    import excel "`file'", sheet("HHA") firstrow allstring clear
    
        // Convert all variable names to lowercase
    foreach var of varlist * {
        local lowername = lower("`var'")
        capture rename `var' `lowername'
		
    save "`filename'", replace
}
}


//Combine all hha dta (Append)



use "data_1", clear
gen source = "data_1"

// Loop through files 1 to 20
forvalues i = 2/27 {
    append using "data_`i'.dta"
	replace source = "data_`i'" if missing(source)
}

// Save the appended dataset
save "hha_2020_2024.dta", replace

**Check observations for Samburu, Isiolo and Marsabit

table county

//keep if inlist(county, "Samburu", "Marsabit", "Isiolo")


//use "$intermediate/hha_all/master_hha.dta", clear
//Destring numeric variabels 

destring qid year-Long malemembers-milkanimals averagemilkprice-bagsharvested normalwatersource csi_reliedonless- hfc_condimentssource malecasuallabour - livelihoodzoneid, replace

//Keep variables of interest 

//Food aid 

tabulate foodstocksources,generate(source)

ren source1 received_food_aid
replace received_food_aid=0 if received_food_aid==.


keep qid-milksource hfc_graindays-hfc_condimentssource divisionid-datecaptured received_food_aid headeducationlevel mainhhincomesource headgender respondentgender malemembers femalemembers childrenbelow5



save "hha_2020_2024.dta", replace


//MUAC 

cd "$intermediate/muac_by_year/2020_2024"

local myfiles : dir "." files "*.xlsx"

foreach file of local myfiles {
    local filename = subinstr("`file'", ".xlsx", "", .)
    
    // Import from the "HHA" sheet
    import excel "`file'", sheet("MUAC") firstrow allstring clear
    
        // Convert all variable names to lowercase
    foreach var of varlist * {
        local lowername = lower("`var'")
        capture rename `var' `lowername'
		
    save "`filename'", replace
}
}


use "data_1", clear

// Loop through files 1 to 20
forvalues i = 2/15 {
    append using "data_`i'.dta"
}

// Save the appended dataset
save "muac_2020_2024.dta", replace


// Load the final combined data and save it



//use "$intermediate/muac_all/master_muac.dta", clear 
**Check observations for Samburu, Isiolo and Marsabit

table county

//keep if inlist(county, "Samburu", "Marsabit", "Isiolo") :Recall some datasets have no county names !! Do this after all merge


//Destring numeric variabels 

destring muacindicatorid qid year muac ageinmonths liveinhousehold divisionid- livelihoodzoneid, replace


order qid siteid county-livelihoodzone livelihoodzoneid divisionid countyid, first


duplicates report qid muacindicatorid

duplicates tag qid muacindicatorid, gen(dup_tag)

tab dup_tag 

save "muac_2020_2024.dta", replace


///Clean muac and drop outliers then  aggregate at household mean before merging to hh (multiple children were measured muac)

//drop under 6 months and over 60 months
use "muac_2020_2024.dta", clear
count if ageinmonths <=6 | ageinmonths >60 //806 children 


drop if ageinmonths <=6 | ageinmonths >60


//We methodically replace outliers with mean of non outliers 

* Calculate quartiles
quietly summarize muac, detail
local q1 = r(p25)
local q3 = r(p75)
local iqr = `q3' - `q1'

* Define outlier thresholds
local lower_bound = `q1' - 1.5 * `iqr'
local upper_bound = `q3' + 1.5 * `iqr'

* Create a temporary variable to identify non-outliers
gen non_outlier = (muac >= `lower_bound' & muac <= `upper_bound') if !missing(muac)

* Calculate mean of non-outliers
gen muac_clean=muac

quietly summarize muac if non_outlier == 1

local mean_non_outliers = r(mean)

* Replace outliers with the mean (CORRECTED LINE)

replace muac_clean = `mean_non_outliers' if non_outlier == 0 & !missing(muac)

* Drop temporary variable
drop non_outlier muac 

ren muac_clean muac

order muac, before(muac_color)
//compute each child muac z-score as per WHO

gen muac_cm=muac/10


//drop missing gender 

drop if gender==""

gen gender_clean = trim(gender)

* Verify the cleaned variable
tab gender_clean
describe gender_clean

drop gender 

ren gender_clean gender

order gender, after(childname)

* Now use the cleaned variable in zanthro
egen muac_z = zanthro(muac_cm, aca, WHO), xvar(ageinmonths) ///
             gender(gender) gencode(f=Female, m=Male) ageunit(month)

			 
// Generate mutually exclusive malnutrition categories
gen malnutrition_status = .
replace malnutrition_status = 0 if muac_z != . & muac_z >= -1    // Normal
replace malnutrition_status = 1 if muac_z < -1 & muac_z >= -2    // At risk  
replace malnutrition_status = 2 if muac_z < -2 & muac_z >= -3    // MAM
replace malnutrition_status = 3 if muac_z < -3                   // SAM

// Create dummy variables from the categorical variable
gen is_normal = (malnutrition_status == 0)
gen is_at_risk = (malnutrition_status == 1) 
gen is_mam = (malnutrition_status == 2)
gen is_sam = (malnutrition_status == 3)
gen is_malnourished = (malnutrition_status >= 2)  // MAM or SAM

// Label the categorical variable
label define malnut_status 0 "Normal" 1 "At risk" 2 "MAM" 3 "SAM"
label values malnutrition_status malnut_status

//Gender 

table gender

gen child_sex_male=0 if gender!=""
replace child_sex_male=1 if gender=="Male"

table child_sex_male

//Illnesses (Any illness would be 1 otherwise 0, missing meant no illness reported )

gen suffered_illness=0 
replace suffered_illness=1 if sufferedillnesses!=""

gen age_grp= 1 if ageinmonths<6

replace age_grp=2 if ageinmonths>=6 & ageinmonths<=24

replace age_grp=3 if ageinmonths>24
label define age_grplab 1 "under 6 months" 2 "6-24 months" 3 "Over 24 months"
label values age_grp age_grplab

tabulate age_grp,gen(agegroup)

	 
save "muac_2020_2024_for_sum_stats.dta", replace			 



		 
collapse muac_z muac is_mam is_at_risk is_sam child_sex_male suffered_illness is_malnourished agegroup* ageinmonths,by(qid siteid county subcounty ward livelihoodzone livelihoodzoneid divisionid countyid year month)

duplicates report qid

duplicates drop qid, force //6 obs

mdesc muac muac_z

save "muac_2020_2024_hh_level", replace	

//Merging with hha 



//MUAC 

use "$intermediate/hha_by_year/2020_2024/hha_2020_2024", clear


duplicates report qid


duplicates tag qid, gen(dup_tag)

tab dup_tag
		
//Since the two values are exacly the same, drop any

duplicates drop qid, force //5138 obs

//drop duplicates 


merge 1:1 qid using "$intermediate/muac_by_year/2020_2024/muac_2020_2024_hh_level"


 //Not matched                        37,694
     //from master                    37,639  (_merge==1)
      //from using                         55  (_merge==2)

//Data has HHA but not MUAC
keep if _merge==3 

table year //Notice 2020 and 2022 thrown out because 

		
//keep if inlist(county, "Samburu", "Marsabit", "Isiolo")
		
drop _merge dup_tag		

save "$intermediate/hha_muac_all/hha_muac_2020_2024", replace 


//2. Cleaning 2016-2019

cd "$intermediate/hha_by_year/2016_2019"

local myfiles : dir "." files "*.xlsx"

foreach file of local myfiles {
    local filename = subinstr("`file'", ".xlsx", "", .)
    
    // Import from the "HHA" sheet
    import excel "`file'", sheet("HHA") firstrow allstring clear
    
        // Convert all variable names to lowercase
    foreach var of varlist * {
        local lowername = lower("`var'")
        capture rename `var' `lowername'
		
    save "`filename'", replace
}
}


//Combine all hha dta (Append)



use "data_1", clear

// Loop through files 1 to 20
forvalues i = 2/4 {
    append using "data_`i'.dta"
}

// Save the appended dataset
save "hha_2016_2019.dta", replace

**Check observations for Samburu, Isiolo and Marsabit

//table county

//keep if inlist(county, "Samburu", "Marsabit", "Isiolo")


//use "$intermediate/hha_all/master_hha.dta", clear
//Destring numeric variabels 

destring qid-householdcode malemembers-milkanimals averagemilkconsumedperday averagemilkprice-bagsharvested  dayswatersourceexpectedtolast-hfc_condimentssource malecasuallabour-woodsaleearn, replace
//Keep variables of interest 


//Food aid 

tabulate foodstocksources,generate(source)

ren source1 received_food_aid
replace received_food_aid=0 if received_food_aid==.
keep qid siteid livelihoodzoneid milkanimals keeplivestock datecaptured month year householdcode interviewdate hfc_graindays- hfc_condimentssource lat Long received_food_aid headeducationlevel mainhhincomesource headgender respondentgender malemembers femalemembers childrenbelow5 


save "hha_2016_2019.dta", replace


//MUAC 

cd "$intermediate/muac_by_year/2016_2019"

local myfiles : dir "." files "*.xlsx"

foreach file of local myfiles {
    local filename = subinstr("`file'", ".xlsx", "", .)
    
    // Import from the "HHA" sheet
    import excel "`file'", sheet("MUAC") firstrow allstring clear
    
        // Convert all variable names to lowercase
    foreach var of varlist * {
        local lowername = lower("`var'")
        capture rename `var' `lowername'
		
    save "`filename'", replace
}
}


use "data_1", clear

// Loop through files 1 to 20
forvalues i = 2/4 {
    append using "data_`i'.dta"
}

// Save the appended dataset
save "muac_2016_2019.dta", replace


// Load the final combined data and save it



//use "$intermediate/muac_all/master_muac.dta", clear 
**Check observations for Samburu, Isiolo and Marsabit

//table county

//keep if inlist(county, "Samburu", "Marsabit", "Isiolo") :Recall some datasets have no county names !! Do this after all merge


//Destring numeric variabels 

destring muacindicatorid qid ageinmonths-muac, replace


duplicates report qid muacindicatorid

duplicates tag qid muacindicatorid, gen(dup_tag)

tab dup_tag 

save "muac_2016_2019.dta", replace


///Clean muac and drop outliers then  aggregate at household mean before merging to hh (multiple children were measured muac)

//drop under 6 months and over 60 months

count if ageinmonths <=6 | ageinmonths >60 //806 children 


drop if ageinmonths <=6 | ageinmonths >60


//We methodically replace outliers with mean of non outliers 

* Calculate quartiles
quietly summarize muac, detail
local q1 = r(p25)
local q3 = r(p75)
local iqr = `q3' - `q1'

* Define outlier thresholds
local lower_bound = `q1' - 1.5 * `iqr'
local upper_bound = `q3' + 1.5 * `iqr'

* Create a temporary variable to identify non-outliers
gen non_outlier = (muac >= `lower_bound' & muac <= `upper_bound') if !missing(muac)

* Calculate mean of non-outliers
gen muac_clean=muac

quietly summarize muac if non_outlier == 1

local mean_non_outliers = r(mean)

* Replace outliers with the mean (CORRECTED LINE)

replace muac_clean = `mean_non_outliers' if non_outlier == 0 & !missing(muac)

* Drop temporary variable
drop non_outlier muac 

ren muac_clean muac

//compute each child muac z-score as per WHO

gen muac_cm=muac/10


//drop missing gender 

drop if gender==""

gen gender_clean = trim(gender)

* Verify the cleaned variable
tab gender_clean
describe gender_clean

drop gender 

ren gender_clean gender
//Compute z-scores for MUAC using WHO guidelines as well as 

* Now use the cleaned variable in zanthro

egen muac_z = zanthro(muac_cm, aca, WHO), xvar(ageinmonths) ///
             gender(gender) gencode(f=Female, m=Male) ageunit(month)

			 
// Generate mutually exclusive malnutrition categories
gen malnutrition_status = .
replace malnutrition_status = 0 if muac_z != . & muac_z >= -1    // Normal
replace malnutrition_status = 1 if muac_z < -1 & muac_z >= -2    // At risk  
replace malnutrition_status = 2 if muac_z < -2 & muac_z >= -3    // MAM
replace malnutrition_status = 3 if muac_z < -3                   // SAM

// Create dummy variables from the categorical variable
gen is_normal = (malnutrition_status == 0)
gen is_at_risk = (malnutrition_status == 1) 
gen is_mam = (malnutrition_status == 2)
gen is_sam = (malnutrition_status == 3)
gen is_malnourished = (malnutrition_status >= 2)  // MAM or SAM

// Label the categorical variable
label define malnut_status 0 "Normal" 1 "At risk" 2 "MAM" 3 "SAM"
label values malnutrition_status malnut_status


//% below malnourishment threshold 


//Gender 

table gender

gen child_sex_male=0 if gender!=""
replace child_sex_male=1 if gender=="Male"

table child_sex_male

//Illnesses (Any illness would be 1 otherwise 0, missing meant no illness reported )

gen suffered_illness=0 
replace suffered_illness=1 if sufferedillnesses!=""
gen age_grp= 1 if ageinmonths<6

replace age_grp=2 if ageinmonths>=6 & ageinmonths<=24

replace age_grp=3 if ageinmonths>24
label define age_grplab 1 "under 6 months" 2 "6-24 months" 3 "Over 24 months"
label values age_grp age_grplab

tabulate age_grp,gen(agegroup)


save "muac_2016_2019_for_sum_stats.dta", replace			 
			 
collapse muac_z muac is_mam is_at_risk is_sam child_sex_male suffered_illness is_malnourished agegroup* ageinmonths, by(qid)

duplicates report qid

mdesc muac muac_z

save "muac_2016_2019_hh_level", replace	

//Merging with hha 

//MUAC 

use "$intermediate/hha_by_year/2016_2019/hha_2016_2019", clear


duplicates report qid


duplicates tag qid, gen(dup_tag)

tab dup_tag

duplicates drop qid, force //1587 obs	
//Since the two values are exacly the same, drop any



//drop duplicates 


merge 1:1 qid using "$intermediate/muac_by_year/2016_2019/muac_2016_2019_hh_level"

table _merge

 //Not matched                        592
     //from master                    592 (_merge==1)
      //from using                      0  (_merge==2)

//Data has HHA but not MUAC =592
keep if _merge==3 

table month year //Notice 2020 and 2022 thrown out because 

		
//keep if inlist(county, "Samburu", "Marsabit", "Isiolo")
		
drop _merge dup_tag	

tab month

* Using a loop approach
generate month_string = ""
forvalues i = 1/12 {
    local month_names "January February March April May June July August September October November December"
    local month_name : word `i' of `month_names'
    replace month_string = "`month_name'" if month == `i'
}	
order month_string, before(month)

drop month 

ren month_string month

destring lat Long, replace

save "$intermediate/hha_muac_all/hha_muac_2016_2019", replace 


//Now we append hha_muac_2020_2024 to hha_muac_2016_2019


append using "$intermediate/hha_muac_all/hha_muac_2020_2024"

* Method 1 with fillmissing is usually the most efficient
describe county subcounty ward livelihoodzone livelihoodzoneid divisionid countyid siteid

//Numeric

fillmissing divisionid countyid, by(siteid)

//String

fillmissing county subcounty ward livelihoodzone, by(siteid)



//Cleaning hh level data


replace headeducationlevel="1. Primary" if headeducationlevel=="Primary"
replace headeducationlevel="3. Technical Training " if headeducationlevel=="3"
replace headeducationlevel="4. University" if headeducationlevel=="4"
replace headeducationlevel="5. No education" if headeducationlevel=="None"
replace headeducationlevel="5. No education" if headeducationlevel=="none"
replace headeducationlevel="5. No education" if headeducationlevel=="5"
replace headeducationlevel="" if headeducationlevel=="ZEINAB SH.FARAH"


tabulate headeducationlevel, generate(head_educ)



//Manage hh variables 


ren head_educ1 	head_educ_primary
ren head_educ2	head_educ_secondary
ren head_educ3	head_educ_technical_training
ren head_educ4	head_educ_university
ren head_educ5	head_educ_none

gen head_some_educ=0 //has some head_educ_primary head_educ_secondary head_educ_technical_training head_educ_university
replace head_some_educ=1 if head_educ_primary==1|head_educ_secondary==1|head_educ_technical_training==1|head_educ_university==1

//Gender

tab headgender

gen head_sex_male=0 if headgender!=""
replace head_sex_male=1 if headgender=="Male"

table head_sex_male


tab respondentgender

gen respondent_sex_male=0 if respondentgender!=""
replace respondent_sex_male=1 if respondentgender=="Male"

table respondent_sex_male


table mainhhincomesource

//Correct inconsistency in labels 

replace mainhhincomesource="6.Other" if mainhhincomesource=="others"


tabulate mainhhincomesource, generate(main_hh_income_source)


gen income_salary=0 if main_hh_income_source1!=.
gen income_livestock=0 if (main_hh_income_source2!=.|main_hh_income_source3!=.|main_hh_income_source4!=.)
gen income_crops=0 if main_hh_income_source5!=.
gen income_labor=0	if main_hh_income_source6!=.
gen income_trade=0	if main_hh_income_source7!=.
gen income_other=0	if main_hh_income_source8!=.

replace income_salary=1 if main_hh_income_source1==1
replace income_livestock=1 if main_hh_income_source2==1|main_hh_income_source3==1|main_hh_income_source4==1

replace income_crops=1 if main_hh_income_source5==1
replace income_labor=1 if main_hh_income_source6==1
replace income_trade=1 if main_hh_income_source7==1
replace income_other=1 if main_hh_income_source8==1


order qid siteid county-livelihoodzone livelihoodzoneid divisionid countyid, first


drop mainhhincomesource main_hh_income_source1-main_hh_income_source8
//Clean consumption days 

// Create cleaned versions with _clean suffix
local food_vars hfc_graindays hfc_rootsdays hfc_pulsesnutsdays hfc_orangevegdays hfc_greenleafydays hfc_othervegdays hfc_orangefruitsdays hfc_otherfruitsdays hfc_meatdays hfc_liverdays hfc_fishdays hfc_eggsdays hfc_milkdays hfc_condimentsdays

foreach var of local food_vars {
    capture confirm variable `var'
    if _rc == 0 {
        quietly count if !missing(`var')
        if r(N) > 0 {
            
            // Calculate quartiles and IQR
            quietly summarize `var', detail
            local q1 = r(p25)
            local q3 = r(p75)
            local iqr = `q3' - `q1'
            
            // Define outlier thresholds
            local lower_bound = `q1' - 1.5 * `iqr'
            local upper_bound = `q3' + 1.5 * `iqr'
            
            // Create cleaned version
            gen `var'_clean = `var'
            quietly summarize `var' if (`var' >= `lower_bound' & `var' <= `upper_bound')
            local mean_non_outliers = r(mean)
            
            replace `var'_clean = `mean_non_outliers' if (`var' < `lower_bound' | `var' > `upper_bound') & !missing(`var')
            
            di "Created `var'_clean - outliers replaced with mean: `mean_non_outliers'"
        }
    }
}

label var agegroup1 "6-24 months"
label var agegroup2 "Over 24 months"

save "$intermediate/hha_muac_all/hha_muac_2016_2024.dta", replace
