# Step 4: the finance layer.
# (a) Amortization: clubs spread a fee evenly over the new contract, so the yearly cost is fee / years.
# (b) Overpay index: fee paid against the model's fair value, averaged by club.
source("R/00_setup.R")
s <- readRDS(file.path(OUT, "sample.rds"))

# (a) New contract length at the buying club, from the first snapshot taken after the move
snap_dates <- data.table(file = c("v214.csv","v249.csv","v308.csv","v428.csv","v505.csv","v590.csv"),
  snap_date = as.IDate(c("2022-12-15","2023-01-25","2023-12-05","2024-05-20","2024-12-05","2025-04-15")))
snaps <- rbindlist(lapply(seq_len(nrow(snap_dates)), function(i) {
  x <- fread(file.path(SNAP, snap_dates$file[i]), select = c("player_id","current_club_id","contract_expiration_date"), colClasses = list(character = "contract_expiration_date"))
  x[, snap_date := snap_dates$snap_date[i]]
}))
cur <- read_raw("players")[, .(player_id, current_club_id, contract_expiration_date = as.character(contract_expiration_date))][, snap_date := as.IDate("2026-07-06")]
snaps <- rbind(snaps, cur)
snaps[, contract_end := as.IDate(substr(contract_expiration_date, 1, 10))]
rec <- merge(s[transfer_date >= as.IDate("2022-06-01")], snaps[, .(player_id, current_club_id, contract_end, snap_date)], by = "player_id")
rec <- rec[snap_date > transfer_date & current_club_id == to_club_id & !is.na(contract_end)]
setorder(rec, tid, snap_date); rec <- rec[, .SD[1], by = tid]
rec[, new_contract_yrs := round(as.numeric(contract_end - transfer_date) / 365.25, 1)]
rec <- rec[new_contract_yrs >= 0.5 & new_contract_yrs <= 6]
rec[, annual_cost_m := transfer_fee / new_contract_yrs / 1e6]
cat("New contracts found:", nrow(rec), " median length:", median(rec$new_contract_yrs), "\n")
amort_top <- rec[order(-annual_cost_m)][1:12, .(player = player_name, buyer = to_club_name, season = as.character(year(transfer_date)),
                                               fee_m = transfer_fee / 1e6, contract_years = new_contract_yrs, annual_cost_m)]
contract_length <- rec[, .(signings = .N, median_years = median(new_contract_yrs)), by = buy_lg][signings >= 40][order(-median_years)]
contract_length[, league := LEAGUE_NAMES[as.character(buy_lg)]]
print(amort_top); print(contract_length)

# (b) Overpay index. Buyer league is left out of the model on purpose, so a league premium shows up in the index.
d <- s[!is.na(ln_mv)]
m <- lm(ln_fee ~ age + I(age^2) + position + ln_mins + ln_career + g90 + a90 + euro + ln_buyer + winter +
          sell_league + factor(season) + ln_mv, data = d)
d[, resid := residuals(m)]
recent <- d[transfer_date >= as.IDate("2016-07-01")]
club <- recent[, .(purchases = .N, spend_m = sum(transfer_fee) / 1e6, avg = mean(resid)), by = .(to_club_name, buy_league)][purchases >= 15]
club[, overpay_pct := pct(avg)]; setorder(club, -overpay_pct)
sellers <- recent[, .(sales = .N, income_m = sum(transfer_fee) / 1e6, avg = mean(resid)), by = .(from_club_name, sell_league)][sales >= 15]
sellers[, premium_pct := pct(avg)]; setorder(sellers, -premium_pct)
cat("Clubs with 15+ purchases since 2016:", nrow(club), "\n"); print(head(club, 8)); print(tail(club, 5)); print(head(sellers, 5))

saveRDS(list(rec = rec, amort_top = amort_top, contract_length = contract_length, club = club, sellers = sellers,
             deals = d[, .(player_name, transfer_date, from_club_name, to_club_name, transfer_fee, market_value_in_eur, resid)]),
        file.path(OUT, "finance.rds"))
