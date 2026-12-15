# Step 2: hedonic price regression on all paid transfers, 2012/13 to 2025/26.
# log(fee) = player traits + leagues + season. Each coefficient is the market price of one trait.
source("R/00_setup.R")
s <- readRDS(file.path(OUT, "sample.rds"))

controls <- "position + ln_mins + g90 + a90 + euro + tenure + ln_buyer + winter + sell_league + buy_lg + factor(season)"

# 2a. Full explanatory model with age and age squared
m_full <- lm(as.formula(paste("ln_fee ~ age + I(age^2) + ln_career +", controls)), data = s)
cat("R squared:", round(summary(m_full)$r.squared, 3), "\n")
print(robust(m_full)[!grepl("season", rownames(robust(m_full))), ], digits = 3)

# 2b. Age curve in bands, against 23 to 25 year olds (career minutes left out, it moves with age)
s[, age_band := cut(age, c(15, 19, 21, 23, 25, 27, 29, 31, 39),
                    labels = c("Under 19","19 to 21","21 to 23","23 to 25","25 to 27","27 to 29","29 to 31","31 and over"))]
s[, age_band := relevel(age_band, "23 to 25")]
m_age <- lm(as.formula(paste("ln_fee ~ age_band +", controls)), data = s)
age_curve <- data.table(age_band = levels(s$age_band))
age_curve[, pct_vs_23_25 := ifelse(age_band == "23 to 25", 0, pct(coef(m_age)[paste0("age_band", age_band)]))]
age_curve[, transfers := as.integer(table(s$age_band)[age_band])]
age_curve <- age_curve[order(match(age_band, c("Under 19","19 to 21","21 to 23","23 to 25","25 to 27","27 to 29","29 to 31","31 and over")))]
print(age_curve)

# 2c. Buyer league premium for the same player AND the same Transfermarkt value
d <- s[!is.na(ln_mv)]
m_judge <- lm(as.formula(paste("ln_fee ~ age + I(age^2) + ln_mv +", controls)), data = d)
rt <- robust(m_judge); k <- grep("^buy_lg", rownames(rt))
buyer <- data.table(code = sub("buy_lg", "", rownames(rt)[k]), pct_vs_pl = pct(rt[k, 1]), p = rt[k, 4])
buyer <- rbind(data.table(code = "GB1", pct_vs_pl = 0, p = NA_real_), buyer)
buyer[, `:=`(league = LEAGUE_NAMES[code], transfers = as.integer(table(d$buy_lg)[code]),
             significant = fifelse(is.na(p), "reference", fifelse(p < 0.05, "yes", "no")))]
buyer <- buyer[order(-pct_vs_pl)]
print(buyer)
fee_to_crowd <- d[, .(median_ratio = median(transfer_fee / market_value_in_eur)), by = buy_lg][order(-median_ratio)]

# 2d. Out of time test: train to 2023/24, predict 2024/25 and 2025/26
test <- s$season %in% c("24/25", "25/26")
tr <- s[!test]; te <- s[test & !is.na(ln_mv)]
f_pred <- as.formula(paste("ln_fee ~ age + I(age^2) + ln_career +", sub("factor\\(season\\)", "year", controls)))
te[, pred_stats := predict(lm(f_pred, tr), te)]
te[, pred_judge := predict(lm(update(f_pred, . ~ . + ln_mv), tr[!is.na(ln_mv)]), te)]
set.seed(1)
rf_vars <- c("age","ln_mins","ln_career","g90","a90","euro","tenure","ln_buyer","winter","year","position","sell_league","buy_lg")
rf <- ranger::ranger(x = as.data.frame(tr[, ..rf_vars]), y = tr$ln_fee, num.trees = 500, min.node.size = 20)
te[, pred_forest := predict(rf, as.data.frame(te[, ..rf_vars]))$predictions]
te[, pred_crowd := ln_mv]
score <- function(p) list(typical_miss = exp(median(abs(p - te$ln_fee))) - 1,
                          within_25pct = mean(abs(exp(p - te$ln_fee) - 1) <= 0.25),
                          mae_eur_m = mean(abs(exp(p) - te$transfer_fee)) / 1e6)
acc_all <- rbindlist(lapply(c("pred_crowd","pred_stats","pred_forest","pred_judge"), function(k) c(model = k, score(te[[k]]))))
print(acc_all)

saveRDS(list(m_full = m_full, age_curve = age_curve, buyer = buyer, fee_to_crowd = fee_to_crowd, acc_all = acc_all),
        file.path(OUT, "hedonic.rds"))
