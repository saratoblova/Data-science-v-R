# Čo ženie prechod na elektromobily (téma 7)

## Znenie témy na nahlásenie (Excel)

- **Používateľ:** Ministerstvo hospodárstva SR (alebo dovozca automobilov)
- **Otázka:** Ktoré faktory vysvetľujú podiel nových batériových elektromobilov v krajinách EÚ?
- **Teória:** difúzia inovácií (Rogersova S-krivka prijatia) a cenová elasticita / substitúcia
- **H1:** Vyššie príjmy (HDP na obyvateľa v PPS) zvyšujú podiel elektromobilov.
- **H2:** Drahšia elektrina pre domácnosti podiel elektromobilov znižuje.
- **H3:** Rast cien pohonných hmôt podiel elektromobilov zvyšuje.
- **Zdroj dát (API):** Eurostat cez balík `eurostat`
  - `road_eqr_carpda` – nové osobné autá podľa pohonu (podiel BEV = ELC / TOTAL)
  - `nrg_pc_204` – ceny elektriny pre domácnosti, pásmo DC, s daňami, EUR/kWh (polročne → ročný priemer)
  - `nama_10_pc` – HDP na obyvateľa, `B1GQ`, `CP_PPS_EU27_2020_HAB`
  - `prc_hicp_aind` – HICP palivá a mazivá, `coicop = CP0722`, `INX_A_AVG` (2015 = 100)
- **Kľúč spojenia:** geo + rok; hlavná vzorka EÚ27, Nórsko ako kontrola citlivosti

## Poradie spustenia

1. `source("R/Data.R")` – raz, s internetom. Uloží `data/ev_data_<dátum>.csv`, `data/ev_data.csv`, `data/zdroje.rds`.
2. Render `Kod.qmd` – uloží aj `data/vysledky.rds`.
3. Render `Dashboard.qmd` – číta iba `data/vysledky.rds`.

Potrebné balíky: `eurostat`, `tidyverse`, `glmnet`, `knitr`, `scales`, `broom`.