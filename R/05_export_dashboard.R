# Step 5: write the dashboard's data files. Each JSON file carries the scripts that made it.
source("R/00_setup.R")
h <- readRDS(file.path(OUT, "hedonic.rds")); k <- readRDS(file.path(OUT, "contract.rds")); f <- readRDS(file.path(OUT, "finance.rds"))
s <- readRDS(file.path(OUT, "sample.rds"))
dir.create(file.path(OUT, "dashboard"), showWarnings = FALSE)

code <- lapply(sort(list.files("R", full.names = TRUE)), function(p)
  list(label = basename(p), value = paste(readLines(p, warn = FALSE), collapse = "\n"), type = "code", lang = "r"))
input <- list(label = "Input", value = "Transfermarkt open dataset (dcaribou/transfermarkt-datasets, data to July 2026) plus six Kaggle snapshots of players.csv (versions 214, 249, 308, 428, 505, 590)")
save <- function(name, rows, note = NULL) {
  meta <- c(list(input), if (!is.null(note)) list(list(label = "Note", value = note)), code)
  write_json(list(rows = rows, meta = meta), file.path(OUT, "dashboard", paste0(name, ".json")), auto_unbox = TRUE, digits = 6, na = "null")
  cat(name, nrow(as.data.frame(rows)), "\n")
}
lg <- function(x) unname(LEAGUE_NAMES[x])

save("age_curve", h$age_curve, "Fee difference against a 23 to 25 year old with the same position, minutes, goals and assists per 90, European football, tenure, buying club squad value, both leagues and season. OLS on log fee, robust standard errors.")
save("buyer_league", h$buyer[, .(league, code, pct_vs_pl, transfers, significant)], "Fee difference against a Premier League buyer, for the same player stats and the same Transfermarkt value at the time of the move.")
b <- copy(k$buckets); setnames(b, "bucket", "years_left"); b[, years_left := as.character(years_left)]
save("contract_buckets", b, "Contract time left at the selling club, read from the last snapshot before each window. 2,043 paid transfers, winter 2022/23 to summer 2025.")
save("model_accuracy", k$acc, "Trained on winter 2022/23 to summer 2024, tested on winter 2024/25 and summer 2025 (796 transfers). Typical miss is the median error as a share of the real fee.")
save("summary", data.table(transfers = nrow(s), contract_transfers = nrow(k$cw), first_season = "2012/13", last_season = "2025/26",
  contract_year_pct = unname(k$effect$contract_year_pct), contract_year_beyond_crowd_pct = unname(k$effect$beyond_crowd_pct),
  pl_fee_to_crowd = h$fee_to_crowd[buy_lg == "GB1", median_ratio], serie_a_vs_pl = h$buyer[code == "IT1", pct_vs_pl],
  crowd_within_25 = k$acc[model == "Transfermarkt value alone", within_25pct], under19_vs_23_25 = h$age_curve[age_band == "Under 19", pct_vs_23_25]))
clubs <- rbind(head(f$club, 12), tail(f$club, 12))
save("club_overpay", clubs[, .(club = to_club_name, league = lg(buy_league), purchases, spend_m, overpay_pct)],
  "Average gap between the fee paid and the model fair value (stats plus Transfermarkt value, buyer league left out), clubs with 15 or more purchases since summer 2016. Contract length is not in this model.")
save("best_sellers", head(f$sellers, 10)[, .(club = from_club_name, league = lg(sell_league), sales, income_m, premium_pct)])
save("amortization_top", f$amort_top, "Fee divided by the length of the new contract, read from the first snapshot after the move. Straight line amortization, as clubs book it.")
save("contract_length", f$contract_length[, .(league, signings, median_years)])

# Calculator coefficients, named the way the dashboard's calculator reads them
rename <- function(t) {
  t <- sub("^\\(Intercept\\)$", "Intercept", t); t <- sub("^I\\(age\\^2\\)$", "I(age ** 2)", t)
  for (p in c(pos_c = "position", sell_c = "sell_league", buy_c = "buy_lg", window_c = "window"))
    t <- sub(paste0("^", names(which(c(pos_c = "position", sell_c = "sell_league", buy_c = "buy_lg", window_c = "window") == p)), "(.+)$"),
             paste0("C(", p, ")[T.\\1]"), t)
  t
}
calc <- rbindlist(lapply(names(k$calc), function(nm) {
  m <- k$calc[[nm]]; cf <- coef(m); cf <- cf[!is.na(cf)]
  rbind(data.table(model = nm, term = rename(names(cf)), coef = unname(cf)),
        data.table(model = nm, term = "resid_sd", coef = sigma(m)))
}))
save("calculator_model", calc, "OLS on log fee, 2,043 transfers with contract data, winter 2022/23 to summer 2025. The calculator uses the summer 2025 window as its baseline. The range is the middle half of likely fees.")
