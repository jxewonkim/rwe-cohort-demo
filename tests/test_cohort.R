library(testthat)
source("R/01_simulate.R")
source("R/02_quality.R")
source("R/03_cohort.R")

origin <- as.Date("2020-01-01")

test_that("오류를 행별로 구분하고 결측과 불가능한 생년은 한 번씩만 제외한다", {
  p <- data.frame(id = 1:4, enrolled = origin, birth_year = c(1960, 1965, 1970, 2030),
                  sex = c("M", "F", NA, "M"), disease = 0, end = origin + 30,
                  death = origin + c(NA, 30, NA, NA))
  rx <- data.frame(id = c(1, 1, 2), drug = "A", start = origin + c(0, 0, -1), days = 5)
  dx <- data.frame(id = c(2, 2), outcome = "X", date = origin + 30, fraction = c(0, 0.5))
  labs <- data.frame(id = 4:1, date = origin, creat = c(1, 1, 20, 88.4), unit = "mg/dL")
  d <- list(patients = p, rx = rx, dx = dx, labs = labs)
  flags <- quality_flags(d)
  expect_equal(lapply(flags, which), list(duplicate_rx = 2L, before_entry = 3L,
    after_death = 2L, unit_error = 4L, missing_sex = 3L, invalid_birth = 4L))
  result <- clean_records(d, flags)
  expect_equal(result$flow$remaining, c(4, 3, 2))
  expect_equal(result$data$rx$id, 1)
  expect_equal(result$data$dx$fraction, 0)
  expect_equal(exp(make_cohort(result$data)$log_creat), c(1, 20))
})

test_that("중복과 겹침은 합치고 사건을 마지막 구간에 한 번만 센다", {
  p <- data.frame(id = c(7, 9), enrolled = origin, follow = c(12, 8), event = c(1, 0))
  rx <- data.frame(id = 7, start = origin + c(2, 2, 4, 9), days = c(4, 4, 3, 5))
  z <- split_exposure(p, rx)$intervals
  expect_equal(z$tstart, c(0, 2, 7, 9, 0))
  expect_equal(z$tstop, c(2, 7, 9, 12, 8))
  expect_equal(z$current, c(0, 1, 0, 1, 0))
  expect_equal(z$event, c(0, 0, 0, 1, 0))
  grace <- split_exposure(p, rx, 2)$intervals
  expect_equal(grace$tstop, c(2, 12, 8))
  expect_equal(grace$current, c(0, 1, 0))
})

test_that("시작 또는 종료 시각의 사건은 직전 상태에 귀속한다", {
  p <- data.frame(id = 1:3, enrolled = origin, follow = c(5, 10, 8), event = 1)
  rx <- data.frame(id = 1:3, start = origin + c(5, 5, -2), days = 5)
  d <- split_exposure(p, rx)
  expect_equal(d$person$ever, c(0, 1, 1))
  expect_equal(d$intervals$current[d$intervals$event == 1], c(0, 1, 0))
  expect_equal(d$intervals$tstop, c(5, 5, 10, 3, 8))
})

test_that("누적위험 역변환은 복용 기간에만 위험률을 바꾼다", {
  # (2, 4], (6, 8]에서 위험률이 두 배면 경계의 누적위험은 2, 6, 8, 12다.
  starts <- cbind(rep(2, 5), rep(6, 5))
  expect_equal(event_time(c(1, 4, 7, 10, 13), starts, matrix(2, 5, 2), 2), c(1, 3, 5, 7, 9))
})
