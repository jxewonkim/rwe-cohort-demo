# 미복용 위험률로 나눈 누적위험을 '남은 일수'로 환산한다.
event_time <- function(budget, starts, lengths, truth) {
  time <- budget
  for (j in seq_len(ncol(starts))) {
    # 시작 전에 발생하면 그대로, 복용 중에는 시간이 더 빨리 흐른다.
    remaining <- pmax(time - starts[, j], 0)
    on_drug <- pmin(remaining / truth, lengths[, j])
    time <- time - (truth - 1) * on_drug
  }
  time
}

simulate_records <- function(n, truth) {
  id <- seq_len(n)
  enrolled <- as.Date("2020-01-01") + sample(0:364, n, replace = TRUE)
  age <- sample(30:84, n, replace = TRUE)
  a <- (age - 55) / 10
  male <- rbinom(n, 1, 0.5)
  disease <- rbinom(n, 1, plogis(-1 + 0.45 * a))
  creat <- round(exp(rnorm(n, 0.08 * male + 0.16 * disease, 0.23)), 3)
  death_day <- ceiling(rexp(n, 0.04 / 365.25))
  follow <- pmin(1095, death_day)
  death_day[death_day > 1095] <- NA
  patients <- data.frame(id, enrolled, birth_year = 2020 - age,
                         sex = ifelse(male == 1, "M", "F"), disease,
                         end = enrolled + follow, death = enrolled + death_day)
  labs <- data.frame(id, date = enrolled, creat, unit = "mg/dL")

  # 처방 계획은 사건 시각과 별도로 만든다. 무처방자는 시작일이 없다.
  prob <- plogis(0.3 + 0.45 * a + 0.9 * disease + 0.6 * log(creat))
  first <- sample(60:720, n, replace = TRUE)
  first[runif(n) > prob] <- Inf
  lengths <- matrix(sample(120:300, 2 * n, replace = TRUE), n, 2)
  second <- first + lengths[, 1] + sample(1:120, n, replace = TRUE)
  starts <- cbind(first, second)
  rate <- 0.09 / 365.25 * exp(0.32 * a + 0.18 * male + 0.65 * disease + 0.45 * log(creat))
  time <- event_time(rexp(n) / rate, starts, lengths, truth)

  # 관찰된 처방과 첫 진단만 기록한다. 일 미만의 시간도 남긴다.
  seen <- starts < pmin(time, follow)
  who <- row(starts)[seen]
  rx <- data.frame(id = who, drug = rep("A", length(who)),
                   start = enrolled[who] + starts[seen], days = lengths[seen])
  cases <- which(time <= follow)
  dx <- data.frame(id = cases, outcome = rep("X", length(cases)),
                   date = enrolled[cases] + floor(time[cases]),
                   fraction = time[cases] %% 1)
  list(patients = patients, rx = rx, dx = dx, labs = labs)
}

inject_errors <- function(raw) {
  p <- raw$patients
  dup <- raw$rx[sample.int(nrow(raw$rx), 100), ]
  early <- sample(p$id, 80)
  prior <- data.frame(id = early, drug = "A", start = p$enrolled[early] - 10, days = 90)
  late <- sample(p$id[!is.na(p$death)], 60)
  after <- data.frame(id = late, outcome = "X", date = p$death[late] + 10, fraction = 0)
  unit <- sample(p$id, 120)
  missing <- sample(p$id, 90)
  invalid <- sample(setdiff(p$id, missing), 70)

  raw$rx <- rbind(raw$rx, dup, prior)
  raw$dx <- rbind(raw$dx, after)
  raw$labs$creat[unit] <- raw$labs$creat[unit] * 88.4
  raw$patients$sex[missing] <- NA_character_
  raw$patients$birth_year[invalid] <- 2030L
  planted <- c(duplicate_rx = nrow(dup), before_entry = nrow(prior),
               after_death = nrow(after), unit_error = length(unit),
               missing_sex = length(missing), invalid_birth = length(invalid))
  list(raw = raw, planted = planted)
}
