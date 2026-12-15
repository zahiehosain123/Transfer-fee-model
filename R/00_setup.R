# Shared settings for every script. Run scripts from the repository root.
invisible(Sys.setlocale("LC_CTYPE", "C.UTF-8"))  # keep accented names (João, Liège) intact
suppressPackageStartupMessages({
  library(data.table); library(sandwich); library(lmtest); library(jsonlite)
})
RAW  <- "data/raw"        # Transfermarkt dataset CSVs (see data/README.md)
SNAP <- "data/snapshots"  # players.csv from six Kaggle versions, named v214.csv ... v590.csv
OUT  <- "output"
dir.create(OUT, showWarnings = FALSE)

# The 14 leagues with match-level data in the dataset
COVERED <- c("IT1","ES1","GB1","FR1","TR1","L1","NL1","PO1","BE1","RU1","GR1","SC1","UKR1","DK1")
LEAGUE_NAMES <- c(GB1 = "Premier League", ES1 = "La Liga", IT1 = "Serie A", L1 = "Bundesliga", FR1 = "Ligue 1",
  PO1 = "Liga Portugal", NL1 = "Eredivisie", BE1 = "Belgian Pro League", TR1 = "Super Lig",
  RU1 = "Russian Premier League", GR1 = "Greek Super League", SC1 = "Scottish Premiership",
  UKR1 = "Ukrainian Premier League", DK1 = "Danish Superliga", SA1 = "Saudi Pro League", MLS1 = "MLS", OTHER = "Other leagues")

read_raw <- function(name) fread(file.path(RAW, paste0(name, ".csv.gz")), showProgress = FALSE, encoding = "UTF-8")

# OLS with heteroskedasticity robust (HC1) standard errors, the same as Stata's ", robust"
robust <- function(model) coeftest(model, vcov = vcovHC(model, type = "HC1"))

# Turn a log point coefficient into a percentage effect: exp(b) - 1
pct <- function(b) exp(b) - 1
