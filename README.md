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

1. `source("R/01_stiahnutie_dat.R")` – raz, s internetom. Uloží `data/ev_data_<dátum>.csv`, `data/ev_data.csv`, `data/zdroje.rds`.
2. Render `projekt.qmd` – uloží aj `data/vysledky.rds`.
3. Render `dashboard.qmd` – číta iba `data/vysledky.rds`.

Potrebné balíky (nainštalovať mimo dokumentov): `eurostat`, `tidyverse`, `glmnet`, `knitr`, `scales`, `broom`.

## Čo treba po prvom spustení skontrolovať

Kód nebol spustený (z prostredia, kde vznikol, nebol prístup na Eurostat ani k R). Pri prvom spustení skontrolujte výpisy v konzole:

- `distinct(auta_raw, mot_nrg)` – či existujú kódy `TOTAL`, `ELC`, `ELC_PET_PI`, `ELC_DIE_PI`.
- `distinct(elek_raw, nrg_cons/tax/currency)` – či existujú `KWH2500-4999`, `I_TAX`, `EUR`.
- tabuľka `pred` – rozsah rokov a počet krajín v každom datasete.
- výpis `search_eurostat("recharging")` – či existuje dataset nabíjacích bodov a od ktorého roku (možnosť A pre H3).
- v `projekt.qmd` tabuľka veľkosti vzorky – musí byť aspoň 100 pozorovaní. Ak HICP CP0722 chýba pre niektoré krajiny, zníži to vzorku.

Miesta označené *(doplniť)* v `projekt.qmd` sú zistenia a interpretácie, ktoré treba napísať až podľa skutočných výsledkov.

nvusidfhgfuishv