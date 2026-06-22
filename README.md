# Drought, Food Consumption, and Child Malnutrition in Kenya's ASAL Counties

**National Drought Management Authority (NDMA) — Kenya**

---

## Overview

This repository contains the replication code for a study analyzing how drought affects child malnutrition in Kenya's arid and semi-arid lands (ASAL) counties through food consumption pathways. Using ward-level panel data from NDMA household assessments (2016–2024), satellite-derived vegetation and temperature indices, and WHO-standardized MUAC z-scores, the analysis estimates both the total effect of drought on child nutrition and the share mediated through six food consumption channels.

**Counties covered:** Samburu, Marsabit, Isiolo, Wajir, Turkana, Baringo, Garissa

**Study period:** 2016–2024 (monthly observations)

**Unit of analysis:** Ward-month (1,541 observations across 25 wards)

---

## Research Question

Does drought reduce child nutritional status, and if so, through which food consumption pathways does this effect operate?

---

## Empirical Strategy

### Drought Measurement
Drought is measured using seasonally standardized NDVI z-scores derived from eVIIRS satellite data. Two drought exposure variables are constructed:
- **Recent drought** — average of months 0–2 (current and 2-month lag)
- **Distant drought** — average of months 3–6 (3 to 6-month lag)

### Outcome
Child nutritional status is measured by MUAC (mid-upper arm circumference) z-scores, standardized using WHO 2007 guidelines. Malnutrition categories: normal (z ≥ −1), at risk (−2 ≤ z < −1), moderate acute malnutrition/MAM (−3 ≤ z < −2), severe acute malnutrition/SAM (z < −3).

### Mediation Analysis
For each of six food groups (milk, meat, grains, pulses/nuts, fruits, vegetables), the analysis estimates:
1. **First stage:** Effect of drought on food consumption days per week
2. **Mediation model:** Effect of drought on MUAC z-scores controlling for food consumption
3. **Sobel test:** Statistical significance of the indirect (mediated) effect

All models use high-dimensional fixed effects (`reghdfe`) with ward and time fixed effects, standard errors clustered at the ward level, and frequency weights by household count.

---

## Main Findings

- Drought reduces child MUAC z-scores, with distant drought showing stronger effects than recent drought
- **Pulses/nuts** and **grains** are the primary mediating pathways for recent drought
- **Milk** and **meat** mediate a significant share of distant drought effects, consistent with pastoral livestock depletion occurring over several months
- Effects on school enrollment are not estimated in this project (see `kenya-electrification-education` repo)

---

## Data Sources

See `DATA_SOURCES.md` for full details. Data cannot be publicly shared. Key sources:

| Source | Description | Access |
|--------|-------------|--------|
| NDMA Household Health Assessment (HHA) | Household survey 2016–2024 | NDMA Kenya |
| NDMA MUAC data | Child anthropometric measurements | NDMA Kenya |
| eVIIRS NDVI | Monthly ward-level vegetation index | NDMA / Remote sensing |
| TerraClimate | Monthly ward-level temperature | Public |
| GADM v4.1 | Kenya ward boundaries | Public |

---

## Repository Structure

```
drought-nutrition-mediation/
│
├── README.md
├── DATA_SOURCES.md
├── .gitignore
│
├── 0_master.do
│       Sets global paths using c(username). Run this first.
│       All other scripts are called from here.
│
├── 1_data_management_hha_muac.do
│       Imports and appends multi-year HHA and MUAC Excel files.
│       Cleans variables, removes outliers (IQR method), computes
│       WHO MUAC z-scores, constructs malnutrition categories,
│       collapses MUAC to household level, and merges HHA + MUAC
│       for 2016–2019 and 2020–2024 separately before appending.
│
├── 2_data_management_ndvi_temp.do
│       Imports ward-level eVIIRS NDVI and TerraClimate temperature
│       CSVs. Reshapes from wide to long. Aligns ward names to match
│       HHA data. Merges NDVI and temperature into one panel file.
│
├── 3_further_data_management.do
│       Filters to 7 target ASAL counties. Constructs month codes,
│       livelihood zone dummies, and pastoral zone indicator.
│       Collapses to ward-month level. Merges with NDVI/temperature.
│       Handles missing values via forward/backward carry-forward.
│
├── 4_drought_impact_analytics.do
│       Constructs seasonal drought z-scores and drought dummies at
│       three severity levels (mild/moderate/severe) with lags 0–6.
│       Estimates total effects, first-stage, and mediation models
│       for six food groups. Computes Sobel tests. Exports all
│       tables (.rtf) and mediation summary (.csv).
│
└── DATA_SOURCES.md
```

---

## Replication Instructions

### Step 1 — Add your path to `0_master.do`

Open `0_master.do` and add a block for your username following the pattern already shown:

```stata
if computer == "your_username" {
    global master "C:\path\to\your\project\folder"
}
```

Replace `your_username` with the result of `display c(username)` in Stata, and set the path to wherever you store the project folder.

### Step 2 — Obtain the data

Request NDMA household assessment data directly from the National Drought Management Authority (Kenya). See `DATA_SOURCES.md` for the exact files and folder structure expected.

### Step 3 — Run scripts in order

```
0_master.do → 1_ → 2_ → 3_ → 4_
```

All intermediate and clean datasets are saved automatically. Scripts are cached — if a cleaned file already exists it is loaded rather than reprocessed.

---

## Software

| Tool | Version | Purpose |
|------|---------|---------|
| Stata | 17+ | All analysis |

Key Stata packages (install via `ssc install`):
```stata
ssc install reghdfe
ssc install coefplot
ssc install estout
ssc install mdesc
ssc install labmask
ssc install carryforward
ssc install zanthro
ssc install fillmissing
```

---

## Contact

Vincent Alulu · [valulu@ucsd.edu]
