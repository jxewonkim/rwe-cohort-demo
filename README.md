# Does current use of Drug A change the hazard of a first adverse event X?

[![test](https://github.com/jxewonkim/rwe-cohort-demo/actions/workflows/test.yml/badge.svg?branch=main)](https://github.com/jxewonkim/rwe-cohort-demo/actions/workflows/test.yml)

**All records are simulated. No real drugs, institutions or patients are involved.**
The adjusted time-varying Cox model estimated an HR of 1.52 against a true HR of 1.50.

The simulation sets the hazard of X during current use, and only then, to 1.50 times the hazard when not on the drug. Of 10,000 people enrolled, 9,840 were analyzed, and a first X was observed in 3,700.

| Exposure definition and adjustment | HR (95% CI) | Mean HR across replicates | Bias in log HR | 95% CI coverage |
|---|---:|---:|---:|---:|
| Ever use, fixed at enrollment, adjusted | 0.37 (0.35, 0.40) | 0.3661 | -1.4169 | 0% |
| Current use, unadjusted | 1.95 (1.82, 2.10) | 1.9403 | 0.2514 | 42% |
| Current use, adjusted | 1.52 (1.41, 1.63) | 1.5086 | -0.0006 | 96.5% |

The table combines the [single-cohort estimates](output/models.csv) with the [results of 200 replicates of 1,000 people each](output/simulation.csv). Coverage is the proportion of replicates whose confidence interval contained the true value.

![Hazard ratios and confidence intervals from the three Cox models. The dashed line marks the true value and the solid line marks no difference.](output/forest.png)

**Why does the fixed model even reverse the direction of the association?** Follow-up ends when the first X occurs, so anyone who received a prescription had been free of X until that first prescription. The fixed model counts this waiting time as time on the drug and underestimates the hazard (immortal time bias). When follow-up is split at the start and end of each prescription, the waiting time is counted as time off the drug.

Splitting the time does not remove confounding. The [mean age of ever users](output/baseline.csv) was 59.77 years, compared with 53.81 years for never users. The adjusted models included age, sex, underlying disease and log creatinine. In the [proportional hazards tests](output/ph.csv), the exposure term of the fixed model showed a clear violation. In the adjusted time-varying model, neither the exposure term nor the global test gave a clear signal, but the sex term was borderline.

## How were errors handled?

The [numbers of planted and detected errors](output/quality.csv) matched for every rule. Cleaning removed 100 exact duplicate prescriptions, 80 prescriptions dated before enrollment and 60 diagnoses dated after death, and converted the units of 120 creatinine values mislabeled as mg/dL. The analysis excluded [70 people with an impossible birth year and 90 with missing sex](output/flow.csv).

In the [sensitivity analysis](output/sensitivity.csv), counting the 14 or 30 days after the end of a prescription as current use gave adjusted HRs of 1.477 and 1.462, respectively. Before data cleaning, the HR was 1.531. Cleaning also changes who is analyzed, so this difference cannot be interpreted as the effect of any specific error. The simulation does not model whether patients actually took the drug, or confounders that change during follow-up.

## How to run

Open the top-level folder of the repository in an environment with R and the `survival`, `ggplot2` and `testthat` packages installed.

```sh
Rscript run_all.R
Rscript tests/test_cohort.R
```

This generates the simulated raw data in `data/` and saves the [incidence rates](output/incidence.csv), the [distribution of replicate estimates](output/distribution.png), the [comparison of planted and detected errors](output/quality.png) and other outputs in `output/`. Detailed definitions are in the [analysis plan](docs/SAP.md) (in Korean) and the [data dictionary](docs/data_dictionary.md) (in Korean).
