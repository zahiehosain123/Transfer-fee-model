# Step 3: how much does contract time left change the fee?
# Each transfer is matched to the last archived snapshot before its window, and kept only if the
# snapshot still shows the player at the selling club (so the contract is the one being sold).
source("R/00_setup.R")
s <- readRDS(file.path(OUT, "sample.rds"))

windows <- data.table(window = c("v214","v249","v308","v428","v505","v590"),
  start = as.IDate(c("2022-12-01","2023-05-15","2023-12-01","2024-05-15","2024-12-01","2025-05-15")),
  end   = as.IDate(c("2023-03-15","2023-10-15","2024-03-15","2024-10-15","2025-03-15","2025-10-15")))

parts <- lapply(seq_len(nrow(windows)), function(i) {
  w <- windows[i]
  snap <- fread(file.path(SNAP, paste0(w$window, ".csv")), select = c("player_id","current_club_id","contract_expiration_date"))
  snap[, contract_end := as.IDate(substr(contract_expiration_date, 1, 10))]
  x <- merge(s[transfer_date >= w$start & transfer_date <= w$end], snap[, .(player_id, current_club_id, contract_end)], by = "player_id", all.x = TRUE)
  x[, window := w$window]
  x
})
cw <- rbindlist(parts, fill = TRUE)
cat("Paid transfers in the six windows:", nrow(cw), "\n")
cw <- cw[current_club_id == from_club_id & !is.na(contract_end)]
cw[, yrs_left := pmin(pmax(as.numeric(contract_end - transfer_date) / 365.25, 0), 6)]
cat("Matched to a contract at the selling club:", nrow(cw), "\n")
cw2 <- cw[!is.na(ln_mv)]

base <- "ln_fee ~ age + I(age^2) + position + ln_mins + ln_career + g90 + a90 + euro + ln_buyer + sell_league + buy_lg + window"  # winter is implied by the window
m_stats    <- lm(as.formula(paste(base, "+ yrs_left")), cw2)
m_crowd    <- lm(as.formula(paste(base, "+ ln_mv + yrs_left")), cw2)
m_curve    <- lm(as.formula(paste(base, "+ yrs_left + I(yrs_left^2)")), cw2)
for (m in list(m_stats, m_crowd, m_curve)) { r <- robust(m); print(r[grep("yrs_left", rownames(r)), , drop = FALSE]) }
effect <- list(contract_year_pct = pct(coef(m_stats)["yrs_left"]), beyond_crowd_pct = pct(coef(m_crowd)["yrs_left"]))
cat(sprintf("Each extra contract year: %+.1f%% (stats), %+.1f%% beyond the Transfermarkt value\n",
            100 * effect$contract_year_pct, 100 * effect$beyond_crowd_pct))

# Buckets of contract time left
cw2[, bucket := cut(yrs_left, c(-0.01, 1, 2, 3, 6), labels = c("Under 1 year","1 to 2 years","2 to 3 years","3 years or more"))]
mb  <- lm(as.formula(paste(base, "+ bucket")), cw2)
mbj <- lm(as.formula(paste(base, "+ ln_mv + bucket")), cw2)
buckets <- cw2[, .(transfers = .N, median_fee_m = median(transfer_fee) / 1e6,
                   fee_to_crowd = median(transfer_fee / market_value_in_eur)), keyby = bucket]
buckets[, pct_vs_under1 := fifelse(bucket == "Under 1 year", 0, pct(coef(mb)[paste0("bucket", bucket)]))]
buckets[, pct_vs_under1_beyond_crowd := fifelse(bucket == "Under 1 year", 0, pct(coef(mbj)[paste0("bucket", bucket)]))]
print(buckets)

# Out of time: train on the first four windows, test on winter 2024/25 and summer 2025
tr <- cw2[window %in% c("v214","v249","v308","v428")]; te <- cw2[window %in% c("v505","v590")]
pb <- sub("window", "winter + year", base)
te[, `:=`(crowd = ln_mv,
          stats = predict(lm(as.formula(pb), tr), te),
          stats_contract = predict(lm(as.formula(paste(pb, "+ yrs_left")), tr), te),
          crowd_stats = predict(lm(as.formula(paste(pb, "+ ln_mv")), tr), te),
          crowd_stats_contract = predict(lm(as.formula(paste(pb, "+ ln_mv + yrs_left")), tr), te))]
names_out <- c(crowd = "Transfermarkt value alone", stats = "Stats model", stats_contract = "Stats plus contract",
               crowd_stats = "Stats plus Transfermarkt value", crowd_stats_contract = "Stats, contract and Transfermarkt value")
acc <- rbindlist(lapply(names(names_out), function(k) data.table(model = names_out[[k]],
  typical_miss = exp(median(abs(te[[k]] - te$ln_fee))) - 1,
  within_25pct = mean(abs(exp(te[[k]] - te$ln_fee) - 1) <= 0.25),
  mae_eur_m = mean(abs(exp(te[[k]]) - te$transfer_fee)) / 1e6)))
cat("Train", nrow(tr), "test", nrow(te), "\n"); print(acc)

# Calculator model: same inputs a user can type, summer 2025 window as baseline
cw2[, `:=`(pos_c = relevel(factor(as.character(position)), "Attack"),
           sell_c = relevel(factor(as.character(sell_league)), "BE1"),
           buy_c = relevel(factor(as.character(buy_lg)), "BE1"), window_c = factor(window))]
f_calc <- "ln_fee ~ age + I(age^2) + pos_c + ln_mins + g90 + a90 + euro + sell_c + buy_c + window_c + yrs_left"
k1 <- lm(as.formula(f_calc), cw2); k2 <- lm(as.formula(paste(f_calc, "+ ln_mv")), cw2)

saveRDS(list(cw = cw, effect = effect, buckets = buckets, acc = acc, calc = list(stats = k1, with_value = k2)),
        file.path(OUT, "contract.rds"))
