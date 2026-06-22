	//import data (later merge in NDVI/temp)	
use "$intermediate/hha_muac_all/hha_muac_2016_2024.dta", clear 

table ward

table subcounty

table month

//Retain target counties

keep if inlist(county, "Samburu", "Marsabit", "Isiolo", "Wajir", "Turkana","Baringo", "Garissa")

//Have month as numeric and label

gen month_code = .
local months "January February March April May June July August September October November December"
local i = 1

foreach m of local months {
    replace month_code = `i' if month == "`m'"
    local i = `i' + 1
}

order month_code, a(month)

* Create value labels
label define month_labels 1 "January" 2 "February" 3 "March" 4 "April" ///
                          5 "May" 6 "June" 7 "July" 8 "August" ///
                          9 "September" 10 "October" 11 "November" 12 "December"

* Apply the labels to month_code variable
label values month_code month_labels

* Add variable label
label variable month_code "Month coded numerically (Jan=1, Dec=12)"

* Check the frequency distribution with labels
tab month_code

* Or see both the numeric values and labels
list month month_code in 1/12


*SiteID is ward ID/ Subcounty ID ? 

//We see ward names change at some instance from Bori to Kinnisa siteid 1536. This reveals that siteid is not ward but subcounty
//It's just one case , generally the same county name is given to ward
labmask siteid, values(subcounty)



order ward, after(subcounty)
//Label ward

//Label county 

labmask countyid, values(county)
order countyid siteid, after(qid)

drop county-subcounty divisionid month

order month_code, after(year)

//Proper naming

rename countyid county 
rename siteid subcounty //recall that side ID is a subcounty in data 
//rename livelihoodzoneid livelihoodzone
rename month_code month

order livelihoodzone, after(livelihoodzoneid)


//snapshot of obs (to add consumption )
order ward, after(subcounty)
sum
//some slight differences, so keep consumption with _clean , with outliers treated 

//Drop source varibales 

drop *source *days


*drop foods not rich in protein or do not impact muac----muac is a measure of wasting

drop hfc_condimentsdays_clean

//Drop variables with missing above 90%

mdesc 

drop hfc_rootsdays_clean hfc_orangefruitsdays_clean hfc_greenleafydays_clean hfc_orangefruitsdays_clean hfc_liverdays_clean hfc_fishdays_clean hfc_eggsdays_clean hfc_orangevegdays_clean datecaptured lat Long 


//Compute any logs after  collapse since a household can report 0!!


//HFC for logs (use +0.1 since 0s present)

local cons_vars hfc_graindays_clean hfc_pulsesnutsdays_clean hfc_othervegdays_clean hfc_otherfruitsdays_clean hfc_meatdays_clean hfc_milkdays_clean 


foreach var of varlist `cons_vars'{
	gen `var'_log=log(`var'+0.1)
}

//hhvars 

local hh_vars head_educ_primary head_educ_* malemembers femalemembers milkanimals keeplivestock head_sex_male respondent_sex_male income* keeplivestock milkanimals

sum

tabulate livelihoodzone, generate(zones)

gen pastoral_zone=0
replace pastoral_zone=1 if zones3==1| zones4==1


* Alternative: More explicit counting
bysort ward year month: egen n_households = count(qid)  //Could use bysort ward year_month: gen n_households = _N

* Check the distribution
summarize n_households, detail
bysort ward: summarize n_households


hist n_households //Normal 

collapse muac muac_z is_mam is_sam is_at_risk suffered_illness child_sex_male *_clean head_educ_* malemembers femalemembers keeplivestock head_sex_male respondent_sex_male income* *_log milkanimals is_malnourished head_some_educ received_food_aid pastoral_zone agegroup* ageinmonths (count) n_households = qid, by(county subcounty ward year month)

mdesc

//Clean and label wards

replace ward=proper(ward)

bysort county:tab ward

order ward, after(subcounty)

table ward


mdesc

labelbook

//Duplicates in ward 

duplicates report county ward


//remove / in ward names 

replace ward = subinstr(ward, "/", " ", .)



******************************
//Merge with ndvi and temp data 

merge 1:1 county ward year month using "$intermediate/ndvi_temp_2016_2024"



keep if (county==1 | county==4|county==6|county==7|county==9|county==11)


bysort county:tab ward



keep if _merge==3

drop _merge

//Transformation for ndvi and temperature (xtset and make transforms)
egen time=group(year month)

order time, after(month)

//food aid 
//make education simple

//MUAC completion for missing

*Now fill these strings in missing 

mdesc


sort ward time 

foreach var of varlist milkanimals muac muac_z is_malnourished is_mam is_sam is_at_risk income*{
    
	by ward:carryforward `var', gen(`var'_1) /*Fill next missing with previous value*/
	
	drop `var'

}

gsort ward -time 

foreach var of varlist milkanimals_1 -income_other_1{
    
	by ward:carryforward `var', gen(`var'_2) /*Fill next missing with previous value*/
	
	drop `var'

}


ren *_1_2* *

ren ageinmonths age_child_months


*month and year 

mdesc

save "$clean/hha_muac_ndvi_temp", replace
