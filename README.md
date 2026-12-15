# What sets a transfer fee

A hedonic pricing model of the European football transfer market, built on 7,847 paid transfers from 2012/13 to 2025/26, with a finance layer on amortization and club overpayment.

**[Interactive dashboard](https://claude.ai/artifact/MYK8s3iLX2BdTJKFqUcpKd)**, with all charts and a fair fee calculator.

## Key findings

**Contract length is one of the biggest drivers of fees, and the crowd underprices it.** Each extra year left on a player's contract adds about 29% to his fee, holding age, output, position and both leagues fixed. Even after controlling for his Transfermarkt value, each year still adds about 18%. Players with under a year left sell for a median of 0.65 times their Transfermarkt value. Players with three or more years left sell for 1.15 times it.

**Fees fall steadily with age.** Once output is held fixed, there is no peak in the mid twenties. An under 19 player costs about 72% more than a 23 to 25 year old with the same output, and a player over 31 about 60% less.

**Premier League clubs pay the most for the same player.** For identical stats and the same Transfermarkt value, Serie A and Ligue 1 buyers pay about 22% less than a Premier League buyer, and Bundesliga and La Liga buyers about 35% less. Saudi clubs are the only buyers paying Premier League prices. The median Premier League signing costs 1.27 times the crowd's valuation.

**Premier League clubs also give the longest contracts**, a median of 4.8 years against about 4 elsewhere. Spreading a fee over more years cuts its yearly cost in the accounts.

**Overpay index.** Against the model's fair value, the biggest overpayers since 2016 are Newcastle (+65%), Lille, the leading Saudi clubs and Aston Villa. The clubs that sell furthest above fair value include Almería, Sheffield United and Portimonense.

## Method

The core model is a hedonic price regression (Rosen, 1974). The log of the transfer fee is regressed on the player's traits, so each coefficient reads as the market price of one trait. The variables follow the transfer fee literature reviewed by Frick (2007):

* age and age squared, position
* league minutes, goals and assists per 90 over the 12 months before the move, European football, career minutes
* time at the selling club, the buying club's squad value
* selling league, buying league and season fixed effects
* contract years left, for 2022 to 2025

Standard errors are heteroskedasticity robust (HC1). Following Müller, Simons and Weinmann (2017), every model is tested out of time: trained on earlier windows and scored on later ones, never on random splits that would let the future leak into the past. Each model is benchmarked against Transfermarkt's crowd valuation.

**Contract data.** The open dataset only holds each player's current contract. To recover contract time left at the moment of sale, the analysis uses six archived versions of the dataset, each taken just before a transfer window. A transfer is matched to the last snapshot before its window and kept only if the player still appears at the selling club. That gives 2,043 transfers from winter 2022/23 to summer 2025.

**Finance layer.** Amortization divides each fee by the length of the new contract, read from the first snapshot after the move, which mirrors how clubs book player registrations. The overpay index averages, by club, the gap between the actual fee and the model's fair value.

## How well it predicts

Tested on 796 transfers from winter 2024/25 and summer 2025:

| Model | Typical miss | Within 25% of real fee |
|---|---|---|
| Transfermarkt value alone | 50% | 36% |
| Stats only | 76% | 24% |
| Stats plus contract | 68% | 26% |
| Stats plus Transfermarkt value | 47% | 34% |
| Stats, contract and Transfermarkt value | 45% | 35% |

The combined model beats the crowd on typical error, mostly on cheaper deals, which matches Müller and colleagues. The model is stronger at explaining what drives fees than at forecasting single deals.

## Limits

* Fees and market values come from Transfermarkt. They are reported or crowd figures, not audited ones, and undisclosed fees are left out.
* Match statistics exist for 14 European leagues only, so the sample is players sold from those leagues.
* Summer 2023 contract dates come from a January snapshot, so renewals signed between January and June are missed.
* The overpay index cannot see contract length before 2022, so clubs that sign players on long contracts look like they overpay.
* Some of the league premiums may reflect player quality that neither the stats nor the crowd capture.

## Repository

```
R/00_setup.R             shared settings and helpers
R/01_build_sample.R      one row per paid transfer with the player's traits at the time
R/02_hedonic_model.R     main regression, age curve, league premiums, out of time test
R/03_contract_effect.R   contract time left from archived snapshots
R/04_finance_layer.R     amortization and the overpay index
R/05_export_dashboard.R  data files behind the dashboard
run_all.R                runs everything in order
results/                 the main result tables as CSV
data/README.md           where to download the data
```

To run it, follow `data/README.md`, then from the repository root run `Rscript run_all.R`. It needs the R packages `data.table`, `sandwich`, `lmtest`, `jsonlite` and `ranger`.

## References

* Frick, B. (2007). The football players' labor market: empirical evidence from the major European leagues. *Scottish Journal of Political Economy*, 54(3), 422–446.
* Müller, O., Simons, A., and Weinmann, M. (2017). Beyond crowd judgments: data driven estimation of market value in association football. *European Journal of Operational Research*, 263(2), 611–624.
* Rosen, S. (1974). Hedonic prices and implicit markets: product differentiation in pure competition. *Journal of Political Economy*, 82(1), 34–55.

Data: [transfermarkt-datasets](https://github.com/dcaribou/transfermarkt-datasets) by David Cariboo, CC0.

Author: Zahie Hosain
