make_cohort <- function(raw) {
  p <- raw$patients
  dx <- raw$dx
  lab <- raw$labs
  # 최초 진단만 쓴다. 사망이나 행정 종료보다 늦은 진단은 사건이 아니다.
  dx <- dx[order(dx$date, dx$fraction), ]
  j <- match(p$id, dx$id)
  onset <- as.numeric(dx$date[j] - p$enrolled) + dx$fraction[j]
  limit <- as.numeric(p$end - p$enrolled)
  follow <- pmin(limit, onset, na.rm = TRUE)
  sex <- p$sex
  sex[is.na(sex)] <- "Unknown"
  data.frame(id = p$id, enrolled = p$enrolled, follow,
             event = as.integer(!is.na(onset) & onset <= limit),
             age10 = (age_at_entry(p) - 55) / 10, sex, disease = p$disease,
             log_creat = log(lab$creat[match(p$id, lab$id)]))
}

split_exposure <- function(cohort, rx, grace = 0) {
  # 추적과 겹치는 처방만 남기고 양쪽 끝을 자른다.
  i <- match(rx$id, cohort$id)
  start <- as.numeric(rx$start - cohort$enrolled[i])
  stop <- pmin(start + rx$days + grace, cohort$follow[i])
  start <- pmax(start, 0)
  use <- start < stop
  k <- i[use]
  cohort$ever <- as.integer(seq_len(nrow(cohort)) %in% k)

  # 시작은 +1, 종료는 -1. 환자별 합이 0이므로 다음 환자에서 다시 0이다.
  people <- seq_len(nrow(cohort))
  who <- c(people, people, k, k)
  day <- c(rep(0, length(people)), cohort$follow, start[use], stop[use])
  change <- c(rep(0, 2 * length(people)), rep(1, length(k)), rep(-1, length(k)))
  o <- order(who, day)
  who <- who[o]
  day <- day[o]
  active <- cumsum(change[o]) > 0

  # 같은 시각의 마지막 상태만 사용하고, 노출이 바뀌지 않는 경계는 합친다.
  last <- c(diff(who) != 0 | diff(day) != 0, TRUE)
  who <- who[last]
  day <- day[last]
  active <- active[last]
  boundary <- day == 0 | day == cohort$follow[who] | c(TRUE, diff(active) != 0)
  who <- who[boundary]
  day <- day[boundary]
  active <- active[boundary]
  left <- which(day < cohort$follow[who])
  long <- cohort[who[left], ]
  long$tstart <- day[left]
  long$tstop <- day[left + 1]
  long$current <- as.integer(active[left])
  long$event <- long$event * (long$tstop == long$follow)
  stopifnot(all(long$tstop > long$tstart), sum(long$event) == sum(cohort$event),
            isTRUE(all.equal(sum(long$tstop - long$tstart), sum(cohort$follow))))
  list(person = cohort, intervals = long)
}
