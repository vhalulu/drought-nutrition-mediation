//Import data


import delimited "$raw/ndvi_temp/eVIIRS_NDVI_KENYA_WARDS_2016_2024_MONTHLY_20250905.csv", clear


// Rename all the year-month variables from v11 onwards
local col = 11
forvalues year = 2016/2024 {
    forvalues month = 1/12 {
        local monthstr = string(`month', "%02.0f")
        rename v`col' yr`year'`monthstr'
        local col = `col' + 1
        // Stop at December 2024
        if `year' == 2024 & `month' == 12 {
            continue, break
        }
    }
}


drop v1-objectid constituen county_a_1 count county_nam

//MAke names Proper

replace name=proper(name)

ren name ward


//Code counties as is in HH data

ren county_cod county

replace county=4 if county==11
replace county=6 if county==10
replace county=11 if county==25

replace county=7 if county==8
replace county=1 if county==23
replace county=9 if county==30

//Some alignment for names (Only those in HHA)

replace ward="Bula Pesa" if ward=="Bulla Pesa"
replace ward="Charri" if ward=="Chari"
replace ward="Oldonyiro" if ward=="Oldo/Nyiro"
replace ward="Heilu Manyatta" if ward=="Heillu/Manyatta"
replace ward="Korr" if ward=="Korr/Ngurunit"
replace ward="Sagante" if ward=="Sagante/Jaldesa"

//Consult about which wards to place Kinisa and Bori 
//Also Merille is missing in NDVI, check whether this could have been covered under Laisamis? Ask Njoki

//Drop wards not covered by HHA

table ward

// Check for duplicates in ward-county combinations
duplicates report ward county

// See which ward-county combinations are duplicated
duplicates list ward county

// Get a more detailed view of the duplicates
duplicates tag ward county, gen(dup_flag)
browse if dup_flag > 0


//I have checked and these are genuine repeats, drop 1 for two wards 
duplicates drop ward county, force

reshape long yr, i(ward county) j(date)





//Generate year and month

gen year = floor(date/100)
gen month = mod(date, 100)


order county, first

drop date 

ren yr ndvi 

order year month, after(ward)


//Drop blanks 

drop if ward==""

//Save 

save "$intermediate/ndvi_2016_2024", replace

//Temperature

preserve

import delimited "$raw/ndvi_temp/TERRACLIMATE_TEMPERATURE_KENYA_WARDS_2016_2024_AVERAGE_MONTHLY_20250905.csv", clear


// Rename all the year-month variables from v11 onwards
local col = 11
forvalues year = 2016/2024 {
    forvalues month = 1/12 {
        local monthstr = string(`month', "%02.0f")
        rename v`col' yr`year'`monthstr'
        local col = `col' + 1
        // Stop at December 2024
        if `year' == 2024 & `month' == 12 {
            continue, break
        }
    }
}



drop v1-objectid constituen county_a_1 count county_nam

//MAke names Proper

replace name=proper(name)

ren name ward

//Code counties as is in HH data

ren county_cod county

replace county=4 if county==11
replace county=6 if county==10
replace county=11 if county==25
replace county=7 if county==8
replace county=1 if county==23
replace county=9 if county==30







//Some alignment for names (Only those in HHA)

replace ward="Bula Pesa" if ward=="Bulla Pesa"
replace ward="Charri" if ward=="Chari"
replace ward="Oldonyiro" if ward=="Oldo/Nyiro"
replace ward="Heilu Manyatta" if ward=="Heillu/Manyatta"
replace ward="Korr" if ward=="Korr/Ngurunit"
replace ward="Sagante" if ward=="Sagante/Jaldesa"

//Consult about which wards to place Kinisa and Bori 
//Also Merille is missing in NDVI, check whether this could have been covered under Laisamis? Ask Njoki

//Drop wards not covered by HHA



//wards 


// Check for duplicates in ward-county combinations
duplicates report ward county

// See which ward-county combinations are duplicated
duplicates list ward county

// Get a more detailed view of the duplicates
duplicates tag ward county, gen(dup_flag)
browse if dup_flag > 0


//I have checked and these are genuine repeats, drop 1 for two wards 
duplicates drop ward county, force
reshape long yr, i(ward county) j(date)

//Generate year and month

gen year = floor(date/100)
gen month = mod(date, 100)


order county, first

drop date 

ren yr temp 



//Drop blanks 

drop if ward==""


//Save 

save "$intermediate/temp_2016_2024", replace

restore




//Merge Temp and NDVI


merge 1:1 county ward year month using "$intermediate/temp_2016_2024"

keep if _merge==3

drop _merge


drop dup_flag

//remove / in ward names 

replace ward = subinstr(ward, "/", " ", .)


save "$intermediate/ndvi_temp_2016_2024", replace

 
