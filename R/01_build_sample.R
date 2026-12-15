# Step 1: build one row per paid transfer with the player's traits at the time of the move.
source("R/00_setup.R")

transfers  <- read_raw("transfers");  players <- read_raw("players")
apps       <- read_raw("appearances"); comps   <- read_raw("competitions")
clubs      <- read_raw("clubs");      vals    <- read_raw("player_valuations")
for (d in list(transfers)) d[, transfer_date := as.IDate(transfer_date)]
apps[, date := as.IDate(date)]; vals[, date := as.IDate(date)]

# Paid moves only, July 2012 to the end of the data
tx <- transfers[transfer_fee > 0 & transfer_date >= as.IDate("2012-07-01") & transfer_date <= as.IDate("2026-06-12")]
tx[, tid := .I]

# Tenure: when did he join the club that is selling him?
prev <- transfers[, .(player_id, joined = transfer_date, to_club_id)]
ten <- prev[tx, on = .(player_id, to_club_id = from_club_id, joined < transfer_date), nomatch = 0L,
            .(tid = i.tid, joined_at = max(x.joined)), by = .EACHI]
ten <- ten[, .(joined = max(joined_at)), by = tid]

# Form over the 12 months before the move: minutes, goals, assists, European minutes
apps <- merge(apps, comps[, .(competition_id, type)], by = "competition_id", all.x = TRUE)
apps[, euro := fifelse(type == "international_cup", minutes_played, 0L, na = 0L)]
w <- tx[, .(tid, player_id, from = transfer_date - 365L, to = transfer_date)]
form <- apps[w, on = .(player_id, date >= from, date < to), nomatch = 0L,
             .(mins = sum(minutes_played), goals = sum(goals), assists = sum(assists), euro_mins = sum(euro)), by = .EACHI]
form <- form[, .(tid = w$tid[match(paste(player_id, date), paste(w$player_id, w$from))], mins, goals, assists, euro_mins)]
career <- apps[tx[, .(tid, player_id, to = transfer_date)], on = .(player_id, date < to), nomatch = 0L,
               .(tid, career_mins = sum(minutes_played)), by = .EACHI][, .(tid, career_mins)]

# Buying club's squad value: Transfermarkt valuations of its players over the prior year
bw <- tx[, .(tid, club = to_club_id, from = transfer_date - 365L, to = transfer_date)]
buyer <- vals[bw, on = .(current_club_id = club, date >= from, date <= to), nomatch = 0L,
              .(tid, buyer_squad_value = sum(as.numeric(market_value_in_eur))), by = .EACHI][, .(tid, buyer_squad_value)]

tx <- merge(tx, players[, .(player_id, date_of_birth, position, sub_position, foot, height_in_cm)], by = "player_id")
tx[, age := as.numeric(transfer_date - as.IDate(date_of_birth)) / 365.25]
tx <- merge(tx, clubs[, .(from_club_id = club_id, sell_league = domestic_competition_id)], by = "from_club_id", all.x = TRUE)
tx <- merge(tx, clubs[, .(to_club_id = club_id, buy_league = domestic_competition_id)], by = "to_club_id", all.x = TRUE)
tx[is.na(sell_league), sell_league := "OTHER"]; tx[is.na(buy_league), buy_league := "OTHER"]
for (d in list(ten, form, career, buyer)) tx <- merge(tx, d, by = "tid", all.x = TRUE)
for (v in c("mins","goals","assists","euro_mins","career_mins")) set(tx, which(is.na(tx[[v]])), v, 0)
tx[, tenure_yrs := as.numeric(transfer_date - joined) / 365.25]

# Modelling sample: sold from a league with match data, fee of at least EUR 100k, ages 16 to 38
s <- tx[sell_league %in% COVERED & transfer_fee >= 1e5 & age >= 16 & age <= 38 &
        position %in% c("Goalkeeper","Defender","Midfield","Attack")]
s[, `:=`(ln_fee = log(transfer_fee),
         ln_mv = fifelse(market_value_in_eur > 0, log(market_value_in_eur), NA_real_),
         ln_mins = log1p(mins), ln_career = log1p(career_mins), euro = as.integer(euro_mins > 0),
         ln_buyer = log1p(fifelse(is.na(buyer_squad_value), 0, buyer_squad_value)),
         tenure = pmin(pmax(fifelse(is.na(tenure_yrs), median(tenure_yrs, na.rm = TRUE), tenure_yrs), 0), 10),
         g90 = fifelse(mins >= 450, goals / mins * 90, 0), a90 = fifelse(mins >= 450, assists / mins * 90, 0),
         winter = as.integer(month(transfer_date) %in% c(12, 1, 2, 3)),
         year = year(transfer_date) + month(transfer_date) / 12, season = transfer_season)]
top <- names(sort(table(s$buy_league), decreasing = TRUE))[1:15]
s[, buy_lg := fifelse(buy_league %in% top, buy_league, "OTHER")]
s[, position := relevel(factor(position), "Goalkeeper")]
s[, sell_league := relevel(factor(sell_league), "GB1")]; s[, buy_lg := relevel(factor(buy_lg), "GB1")]
saveRDS(s, file.path(OUT, "sample.rds"))
cat("Sample:", nrow(s), "paid transfers,", sum(!is.na(s$ln_mv)), "with a Transfermarkt value\n")
