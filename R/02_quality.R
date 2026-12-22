# 원자료 행은 내보내지 않고 변수별 현황만 요약한다.
audit_data <- function(raw) {
  rows <- list()
  for (table in names(raw)) {
    d <- raw[[table]]
    for (field in names(d)) {
      x <- d[[field]]
      limits <- if (is.character(x)) sort(unique(x)) else range(x, na.rm = TRUE)
      rows[[length(rows) + 1]] <- data.frame(
        table, field, type = class(x)[1], rows = nrow(d), columns = ncol(d),
        missing = sum(is.na(x)), distinct = length(unique(x[!is.na(x)])),
        range_or_levels = paste(limits, collapse = " to "))
    }
  }
  do.call(rbind, rows)
}

age_at_entry <- function(p) as.integer(format(p$enrolled, "%Y")) - p$birth_year

quality_flags <- function(raw) {
  p <- raw$patients
  rx <- raw$rx
  dx <- raw$dx
  lab <- raw$labs
  # 기본 키와 연결 키가 맞지 않으면 임의로 행을 버리지 않는다.
  stopifnot(!anyNA(p$id), !anyDuplicated(p$id), !anyDuplicated(lab$id),
            setequal(lab$id, p$id), all(rx$id %in% p$id), all(dx$id %in% p$id),
            all(p$end > p$enrolled), all(is.na(p$death) | p$death == p$end),
            all(lab$date == p$enrolled[match(lab$id, p$id)]), all(lab$creat > 0),
            all(rx$days > 0), all(rx$drug == "A"), all(dx$outcome == "X"),
            all(dx$fraction >= 0 & dx$fraction < 1))
  entry <- p$enrolled[match(rx$id, p$id)]
  death <- p$death[match(dx$id, p$id)]
  age <- age_at_entry(p)
  list(duplicate_rx = duplicated(rx), before_entry = rx$start < entry,
       after_death = !is.na(death) & dx$date + dx$fraction > death,
       unit_error = lab$unit == "mg/dL" & lab$creat > 20,
       missing_sex = is.na(p$sex), invalid_birth = age < 30 | age > 84)
}

clean_records <- function(raw, flags) {
  keep_age <- !flags$invalid_birth
  keep <- keep_age & !flags$missing_sex
  remaining <- c(length(keep), sum(keep_age), sum(keep))
  flow <- data.frame(step = c("registered", "valid_age", "known_sex"),
                     excluded = c(0, -diff(remaining)), remaining)
  raw$patients <- raw$patients[keep, ]
  ids <- raw$patients$id
  raw$rx <- raw$rx[!flags$duplicate_rx & !flags$before_entry & raw$rx$id %in% ids, ]
  raw$dx <- raw$dx[!flags$after_death & raw$dx$id %in% ids, ]
  fix <- flags$unit_error
  raw$labs$creat[fix] <- raw$labs$creat[fix] / 88.4
  raw$labs <- raw$labs[raw$labs$id %in% ids, ]
  # 정제 후 시간 순서와 잔여 오류를 다시 확인한다.
  p <- raw$patients
  dx <- raw$dx
  k <- match(dx$id, p$id)
  stopifnot(!any(unlist(quality_flags(raw))), !anyDuplicated(dx$id),
            all(dx$date + dx$fraction > p$enrolled[k]),
            all(dx$date + dx$fraction <= p$end[k]),
            all(raw$rx$start < p$end[match(raw$rx$id, p$id)]))
  list(data = raw, flow = flow)
}
