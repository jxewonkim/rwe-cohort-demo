library(survival)
library(ggplot2)
source("R/01_simulate.R")
source("R/02_quality.R")
source("R/03_cohort.R")
source("R/04_analysis.R")
source("R/05_tables_figures.R")

dir.create("data", showWarnings = FALSE)
dir.create("output", showWarnings = FALSE)
truth <- 1.50
set.seed(20261222)
example <- inject_errors(simulate_records(10000, truth))
raw <- example$raw
for (name in names(raw)) {
  write.csv(raw[[name]], file.path("data", paste0(name, ".csv")), row.names = FALSE)
}

# 주입 정보는 대조표에만 쓴다.
write_table(audit_data(raw), "audit")
flags <- quality_flags(raw)
quality <- data.frame(rule = names(flags), planted = example$planted[names(flags)],
                      detected = vapply(flags, sum, numeric(1)))
write_table(quality, "quality")
stopifnot(all(quality$planted == quality$detected))
clean <- clean_records(raw, flags)
write_table(clean$flow, "flow")
split <- split_exposure(make_cohort(clean$data), clean$data$rx)
write_table(baseline_table(split$person), "baseline")
write_table(incidence_table(split$intervals), "incidence")

fits <- fit_models(split)
models <- model_table(fits, truth)
write_table(models, "models", 2)
write_table(sensitivity(clean$data, raw, fits$tv_adjusted), "sensitivity", 3)
write_table(ph_table(fits), "ph")
write_table(check_main(fits$tv_adjusted, split$intervals), "diagnostics", 5)

# 단일 코호트의 난수 사용량이 달라져도 반복실험은 그대로 유지한다.
set.seed(20261223)
runs <- repeat_study(200, 1000, truth)
write_table(runs, "replicates")
write_table(simulation_table(runs), "simulation", 4)
save_figures(models, runs, quality, truth)
writeLines(capture.output(sessionInfo()), "output/sessionInfo.txt")
message("분석 완료: output/에 표와 그림을 저장했습니다.")
