baseline_table <- function(p) {
  describe <- function(label, x, binary = FALSE) {
    x0 <- x[p$ever == 0]
    x1 <- x[p$ever == 1]
    spread <- function(z) if (binary) sqrt(mean(z) * (1 - mean(z))) else sd(z)
    smd <- (mean(x1) - mean(x0)) / sqrt((spread(x0)^2 + spread(x1)^2) / 2)
    display <- function(z) {
      if (binary) sprintf("%d (%.1f%%)", sum(z), 100 * mean(z)) else
        sprintf("%.2f (%.2f)", mean(z), sd(z))
    }
    data.frame(variable = label, never_n = length(x0), ever_n = length(x1),
               never = display(x0), ever = display(x1), smd = round(smd, 3))
  }
  rbind(describe("age_years", p$age10 * 10 + 55), describe("male", p$sex == "M", TRUE),
        describe("disease", p$disease, TRUE), describe("creat_mg_dl", exp(p$log_creat)))
}

incidence_table <- function(intervals) {
  do.call(rbind, lapply(0:1, function(state) {
    z <- intervals[intervals$current == state, ]
    years <- sum(z$tstop - z$tstart) / 365.25
    cases <- sum(z$event)
    ci <- poisson.test(cases, T = years)$conf.int * 1000
    data.frame(current = state, contributors = length(unique(z$id)), events = cases,
               person_years = round(years, 2), per_1000_py = round(cases * 1000 / years, 2),
               lower = round(ci[1], 2), upper = round(ci[2], 2))
  }))
}

write_table <- function(x, name, digits = NULL) {
  if (!is.null(digits)) {
    num <- vapply(x, is.double, logical(1))
    x[num] <- lapply(x[num], round, digits = digits)
  }
  write.csv(x, file.path("output", paste0(name, ".csv")), row.names = FALSE)
}

# 그림마다 같은 모형 순서와 기준선을 쓴다.
model_plot <- function(d, truth) {
  d$label <- factor(d$model, levels = c("tv_adjusted", "tv_crude", "fixed_ever"),
                    labels = c("Time-varying, adjusted", "Time-varying, crude", "Fixed ever, adjusted"))
  ggplot(d, aes(x = hr, y = label)) +
    geom_vline(xintercept = 1, colour = "#ABB2BA") +
    geom_vline(xintercept = truth, linetype = "dashed", colour = "#B34B1F", linewidth = 0.7) +
    scale_x_log10(breaks = c(0.25, 0.5, 0.75, 1, 1.5, 2, 3, 4, 6)) +
    labs(x = "Hazard ratio (log scale)", y = NULL,
         caption = sprintf("Solid: null HR 1   |   Dashed: true HR %.2f", truth)) +
    theme_minimal(base_size = 12) +
    theme(panel.grid.minor = element_blank(), panel.grid.major.y = element_blank(),
          axis.text = element_text(colour = "#263648"), plot.caption = element_text(hjust = 0))
}

save_figures <- function(models, runs, quality, truth) {
  forest <- model_plot(models, truth) +
    geom_errorbar(aes(xmin = lower, xmax = upper), orientation = "y", width = 0.16,
                  linewidth = 0.8, colour = "#174C65") +
    geom_point(size = 3, colour = "#174C65") + labs(title = "Cox estimates with 95% confidence intervals")
  distribution <- model_plot(runs, truth) +
    geom_boxplot(orientation = "y", fill = "#AFD5DA", colour = "#174C65", width = 0.5) +
    labs(title = sprintf("Estimates across %d simulated cohorts", max(runs$run)))
  errors <- ggplot(quality, aes(y = reorder(rule, planted))) +
    geom_col(aes(x = planted), fill = "#BCD2DF", width = 0.58) +
    geom_point(aes(x = detected), size = 3, colour = "#174C65") +
    labs(x = "Records or people", y = NULL, title = "Planted errors (bars) and detected errors (dots)") +
    theme_minimal(base_size = 12) + theme(panel.grid.major.y = element_blank())
  plots <- list(forest = forest, distribution = distribution, quality = errors)
  for (name in names(plots)) {
    png(file.path("output", paste0(name, ".png")), width = 7.2, height = 3.3,
        units = "in", res = 300, bg = "white")
    print(plots[[name]])
    dev.off()
  }
}
