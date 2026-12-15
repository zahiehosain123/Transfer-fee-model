# Getting the data

The data is not stored in this repository. Two sources are needed.

## 1. The Transfermarkt dataset

Download the full dataset from the [transfermarkt-datasets project](https://github.com/dcaribou/transfermarkt-datasets) (the "Download Dataset" button) or from [Kaggle](https://www.kaggle.com/datasets/davidcariboo/player-scores). Put these files in `data/raw/`, gzipped as they come:

`transfers.csv.gz`, `players.csv.gz`, `appearances.csv.gz`, `competitions.csv.gz`, `clubs.csv.gz`, `player_valuations.csv.gz`

The analysis used the version current to 6 July 2026, the last before the project paused its updates.

## 2. Six historical snapshots of `players.csv`

Contract end dates in the main dataset are only the current ones. To know how much contract a player had left when he was sold, the analysis uses older versions of `players.csv` from Kaggle, one taken before each transfer window. Download `players.csv` from each of these versions and save it in `data/snapshots/` under the name shown:

| Kaggle version | Save as | Taken before |
|---|---|---|
| 214 | `v214.csv` | Winter window 2022/23 |
| 249 | `v249.csv` | Summer window 2023 |
| 308 | `v308.csv` | Winter window 2023/24 |
| 428 | `v428.csv` | Summer window 2024 |
| 505 | `v505.csv` | Winter window 2024/25 |
| 590 | `v590.csv` | Summer window 2025 |

A version's page is `https://www.kaggle.com/datasets/davidcariboo/player-scores/versions/<number>`. Contract dates were added to the dataset in November 2022, so earlier versions cannot be used.
