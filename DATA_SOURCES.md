# Data Sources

This file documents all data used in the project. Raw data cannot be shared publicly.
Place all files exactly as described — scripts use global paths set in `0_master.do`.

---

## 1. NDMA Household Health Assessment (HHA)

**Source:** National Drought Management Authority (NDMA), Kenya  
**Access:** Request directly from NDMA — https://www.ndma.go.ke  
**Coverage:** 2016–2024, monthly rounds across ASAL counties  
**Format:** Excel (.xlsx), one file per survey round, sheet named `"HHA"`

**Place files in:**
```
intermediate/hha_by_year/2016_2019/   ← rounds covering 2016–2019
intermediate/hha_by_year/2020_2024/   ← rounds covering 2020–2024
```

Name files sequentially: `data_1.xlsx`, `data_2.xlsx`, ... as expected by the import loop in `1_data_management_hha_muac.do`.

### Key Variables Used

| Variable | Description |
|----------|-------------|
| `qid` | Unique household ID (merge key) |
| `siteid` | Site/subcounty ID |
| `county` | County name |
| `subcounty` | Subcounty name |
| `ward` | Ward name |
| `year`, `month` | Survey timing |
| `hv206` / `hv226` | Electricity access (not used in this project) |
| `hfc_graindays` | Days grain consumed per week |
| `hfc_milkdays` | Days milk consumed per week |
| `hfc_meatdays` | Days meat consumed per week |
| `hfc_pulsesnutsdays` | Days pulses/nuts consumed per week |
| `hfc_otherfruitsdays` | Days other fruits consumed per week |
| `hfc_othervegdays` | Days other vegetables consumed per week |
| `headeducationlevel` | Household head education level |
| `headgender` | Household head gender |
| `respondentgender` | Respondent gender |
| `malemembers` | Number of male household members |
| `femalemembers` | Number of female household members |
| `childrenbelow5` | Number of children below age 5 |
| `milkanimals` | Number of milking animals |
| `keeplivestock` | Whether household keeps livestock |
| `mainhhincomesource` | Main household income source |
| `foodstocksources` | Source of food stocks (used to construct food aid dummy) |
| `lat`, `Long` | GPS coordinates |

---

## 2. NDMA MUAC Data

**Source:** National Drought Management Authority (NDMA), Kenya  
**Access:** Request directly from NDMA  
**Coverage:** 2016–2024, monthly rounds  
**Format:** Excel (.xlsx), one file per survey round, sheet named `"MUAC"`

**Place files in:**
```
intermediate/muac_by_year/2016_2019/
intermediate/muac_by_year/2020_2024/
```

Name files sequentially: `data_1.xlsx`, `data_2.xlsx`, ...

### Key Variables Used

| Variable | Description |
|----------|-------------|
| `qid` | Household ID (merge key to HHA) |
| `muacindicatorid` | Unique child measurement ID |
| `siteid`, `county`, `subcounty`, `ward` | Geographic identifiers |
| `ageinmonths` | Child age in months |
| `gender` | Child gender (Female / Male) |
| `muac` | Mid-upper arm circumference (mm) |
| `sufferedillnesses` | Illnesses suffered (string — used to construct binary) |
| `year`, `month` | Survey timing |

**Sample restriction:** Children aged 6–60 months (under 6 and over 60 dropped per WHO guidelines)

**Outlier treatment:** IQR method — values outside 1.5×IQR replaced with mean of non-outliers

**Z-score computation:** WHO 2007 standards via `zanthro` Stata package (`aca` indicator, age in months)

---

## 3. eVIIRS NDVI — Ward-Level Monthly (2016–2024)

**Source:** NDMA / Remote sensing processing  
**File:** `eVIIRS_NDVI_KENYA_WARDS_2016_2024_MONTHLY_20250905.csv`  
**Format:** Wide CSV — one row per ward, columns `v11` onward = year-month values  
**Coverage:** All Kenya wards, Jan 2016 – Dec 2024

**Place file in:**
```
raw/ndvi_temp/
```

### Processing
- Renamed from wide (`v11`–`v119`) to long format (`yr[YYYYMM]`) then reshaped
- County codes recoded to match HHA coding scheme
- Ward names aligned to HHA spellings (see script for exact replacements)
- Genuine duplicate ward-county combinations dropped (verified manually)

---

## 4. TerraClimate Temperature — Ward-Level Monthly (2016–2024)

**Source:** TerraClimate via NDMA processing  
**File:** `TERRACLIMATE_TEMPERATURE_KENYA_WARDS_2016_2024_AVERAGE_MONTHLY_20250905.csv`  
**Format:** Wide CSV — same structure as NDVI file  
**Download:** https://www.climatologylab.org/terraclimate.html (public)

**Place file in:**
```
raw/ndvi_temp/
```

Processing identical to NDVI — see `2_data_management_ndvi_temp.do`.

---

## 5. GADM Kenya Ward Boundaries

**Source:** GADM v4.1  
**Download:** https://gadm.org/download_country.html (select Kenya, level 2)  
**File:** `gadm41_KEN_2.shp`  
**Access:** Public

**Place file in:**
```
raw/Admin/
```

Used for subcounty spatial join to DHS clusters (in Kenya electrification project — not directly used in this workflow but present in project folder).

---

## Folder Structure Expected by Scripts

```
NDMA/
├── raw/
│   ├── ndvi_temp/
│   │   ├── eVIIRS_NDVI_KENYA_WARDS_2016_2024_MONTHLY_20250905.csv
│   │   └── TERRACLIMATE_TEMPERATURE_KENYA_WARDS_2016_2024_AVERAGE_MONTHLY_20250905.csv
│   └── Admin/
│       └── gadm41_KEN_2.shp
│
├── intermediate/
│   ├── hha_by_year/
│   │   ├── 2016_2019/    ← data_1.xlsx ... data_N.xlsx
│   │   └── 2020_2024/    ← data_1.xlsx ... data_N.xlsx
│   ├── muac_by_year/
│   │   ├── 2016_2019/
│   │   └── 2020_2024/
│   ├── hha_muac_all/
│   └── ndvi_temp/
│
├── clean/
├── output/
│   └── cluster_ward/     ← all .rtf tables and .csv mediation results
│
└── do_revised_oct_19_2025/   ← scripts (this repo)
```

---

## Reproducibility Checklist

- [ ] NDMA HHA Excel files placed in `intermediate/hha_by_year/2016_2019/` and `2020_2024/`
- [ ] NDMA MUAC Excel files placed in `intermediate/muac_by_year/2016_2019/` and `2020_2024/`
- [ ] NDVI CSV placed in `raw/ndvi_temp/`
- [ ] Temperature CSV placed in `raw/ndvi_temp/`
- [ ] Username added to `0_master.do` with correct path
- [ ] All required Stata packages installed (see README)
- [ ] Scripts run in order: `0` → `1` → `2` → `3` → `4`
