fit_adjusted <- function(intervals) {
  coxph(Surv(tstart, tstop, event) ~ current + age10 + sex + disease + log_creat,
        data = intervals, ties = "efron", na.action = na.fail, x = TRUE)
}

fit_models <- function(split) {
  # 첫 모형만 미래의 처방 여부를 등록 시점에 잘못 적용한다.
  list(fixed_ever = coxph(Surv(follow, event) ~ ever + age10 + sex + disease + log_creat,
                          data = split$person, ties = "efron", na.action = na.fail, x = TRUE),
       tv_crude = coxph(Surv(tstart, tstop, event) ~ current, data = split$intervals,
                        ties = "efron", na.action = na.fail, x = TRUE),
       tv_adjusted = fit_adjusted(split$intervals))
}

estimate <- function(fit) {
  # 세 식 모두 첫 항이 노출이다. 신뢰구간은 로그 척도에서 계산한다.
  beta <- unname(coef(fit)[1])
  se <- sqrt(vcov(fit)[1, 1])
  stopifnot(is.finite(beta), is.finite(se), se > 0)
  margin <- qnorm(0.975) * se
  data.frame(hr = exp(beta), lower = exp(beta - margin), upper = exp(beta + margin))
}

model_table <- function(fits, truth) {
  do.call(rbind, lapply(names(fits), function(name) {
    fit <- fits[[name]]
    data.frame(model = name, events = fit$nevent, truth, estimate(fit))
  }))
}

sensitivity <- function(clean, raw, main_fit) {
  clean_p <- make_cohort(clean)
  compare <- function(p, rx, grace, label, fit = NULL) {
    if (is.null(fit)) fit <- fit_adjusted(split_exposure(p, rx, grace)$intervals)
    data.frame(records = label, grace_days = grace, n = nrow(p), events = fit$nevent,
               estimate(fit))
  }
  rbind(compare(clean_p, clean$rx, 0, "clean", main_fit), compare(clean_p, clean$rx, 14, "clean"),
        compare(clean_p, clean$rx, 30, "clean"), compare(make_cohort(raw), raw$rx, 0, "raw"))
}

ph_table <- function(fits) {
  do.call(rbind, lapply(names(fits), function(name) {
    z <- cox.zph(fits[[name]])$table
    data.frame(model = name, term = rownames(z), chisq = z[, 1], df = z[, 2], p = z[, 3])
  }))
}

check_main <- function(fit, intervals) {
  # 이차항을 함께 추가한 모형과 비교한다. 영향도는 환자별로 합산한다.
  curved <- coxph(Surv(tstart, tstop, event) ~ current + age10 + sex + disease + log_creat +
                    I(age10^2) + I(log_creat^2), data = intervals, ties = "efron")
  lr <- 2 * (curved$loglik[2] - fit$loglik[2])
  influence <- residuals(fit, type = "dfbetas", collapse = intervals$id)
  data.frame(quadratic_lr = lr, quadratic_df = 2, quadratic_p = pchisq(lr, 2, lower.tail = FALSE),
             condition_number = kappa(scale(fit$x), exact = TRUE),
             max_abs_exposure_dfbetas = max(abs(influence[, 1])),
             finite_coefficients = all(is.finite(coef(fit))))
}

repeat_study <- function(reps, n, truth) {
  # 매 반복마다 같은 자료에 세 모형을 모두 적합한다.
  runs <- lapply(seq_len(reps), function(i) {
    d <- simulate_records(n, truth)
    split <- split_exposure(make_cohort(d), d$rx)
    data.frame(run = i, n, model_table(fit_models(split), truth))
  })
  do.call(rbind, runs)
}

simulation_table <- function(runs) {
  do.call(rbind, lapply(unique(runs$model), function(name) {
    d <- runs[runs$model == name, ]
    error <- log(d$hr) - log(d$truth)
    covered <- d$lower <= d$truth & d$truth <= d$upper
    reps <- nrow(d)
    data.frame(model = name, n = d$n[1], reps, truth = d$truth[1], mean_hr = mean(d$hr),
               log_bias = mean(error), bias_mcse = sd(error) / sqrt(reps),
               covered = sum(covered), coverage_pct = 100 * mean(covered),
               coverage_mcse_pct = 100 * sd(covered) / sqrt(reps))
  }))
}
