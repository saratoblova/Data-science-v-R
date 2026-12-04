# Stiahne štyri datasety z Eurostat API, upraví ich na ročné údaje,
# spojí ich cez kľúč geo + rok a uloží snímku s dátumom stiahnutia.
#
# Spúšťa sa RAZ (potrebuje internet). projekt.qmd a dashboard.qmd potom
# pracujú len so snímkou v priečinku data/, takže sa vyrenderujú aj offline.
#
# Spustenie z koreňového priečinka projektu:  source("R/01_stiahnutie_dat.R")

# =============================================================================
#stiahneme si potrebné knižnice (prípadne nainštalujeme v Packages > Install)

library(eurostat)   # prístup k Eurostat API
library(dplyr)      # manipulácia s dátami
library(tidyr)      # pivot_wider / pivot_longer
library(readr)      # zápis CSV

dir.create("data", showWarnings = FALSE)   # priečinok na snímky (relatívna cesta)
datum_stiahnutia <- Sys.Date()             # dátum stiahnutia ide do názvu súboru

# Krajiny: EÚ27 + Nórsko, Island, Švajčiarsko (EFTA ako porovnanie).
# Pozor: Eurostat používa kód EL pre Grécko (nie GR).
eu27  <- eurostat::eu_countries$code
krajiny <- c(eu27, "NO", "IS", "CH")

# Pomocná funkcia na sťahovanie: staršie verzie balíka eurostat volajú stĺpec
# s časom "time", novšie "TIME_PERIOD". Premenujeme ho vždy na TIME_PERIOD,
# aby zvyšok skriptu fungoval v oboch verziách.
stiahni <- function(kod, ...) {
  d <- get_eurostat(kod, time_format = "raw", cache = FALSE, ...)
  if ("time" %in% names(d) && !"TIME_PERIOD" %in% names(d)) {
    d <- rename(d, TIME_PERIOD = time)
  }
  stopifnot("TIME_PERIOD" %in% names(d))   # ak nie je ani jeden, zastav s chybou
  d
}

# Pomocná funkcia: zo stĺpca TIME_PERIOD (dátum alebo text "2023-S1") vyberie rok
na_rok <- function(x) as.integer(substr(as.character(x), 1, 4))

# -----------------------------------------------------------------------------
# 1) Nové osobné autá podľa druhu pohonu (road_eqr_carpda)
# -----------------------------------------------------------------------------
auta_raw <- stiahni("road_eqr_carpda")

# Kontrola, aké kódy pohonu a jednotiek dataset obsahuje (vypíše do konzoly)
print(distinct(auta_raw, mot_nrg))
print(distinct(auta_raw, unit))

auta <- auta_raw |>
  filter(geo %in% krajiny, unit == "NR") |>          # počet áut, len vybrané krajiny
  mutate(rok = na_rok(TIME_PERIOD)) |>
  filter(mot_nrg %in% c("TOTAL", "ELC", "ELC_PET_PI", "ELC_DIE_PI")) |>
  # plug-in hybridy (benzín + nafta) zlúčime do jednej kategórie PHEV
  mutate(mot_nrg = if_else(mot_nrg %in% c("ELC_PET_PI", "ELC_DIE_PI"), "PHEV", mot_nrg)) |>
  group_by(geo, rok, mot_nrg) |>
  summarise(values = sum(values), .groups = "drop") |>   # NA ostane NA (chýbajúci údaj)
  pivot_wider(names_from = mot_nrg, values_from = values) |>   # tidy: 1 riadok = krajina-rok
  mutate(
    podiel_bev  = 100 * ELC / TOTAL,                  # % čisto elektrických (hlavná premenná)
    podiel_phev = 100 * PHEV / TOTAL                  # % plug-in hybridov (doplnková)
  ) |>
  select(geo, rok, nove_auta = TOTAL, nove_bev = ELC, podiel_bev, podiel_phev)

# -----------------------------------------------------------------------------
# 2) Ceny elektriny pre domácnosti (nrg_pc_204), polročné -> ročný priemer
#    Pásmo DC (2 500–4 999 kWh/rok) = typická domácnosť; vrátane všetkých daní; EUR/kWh
# -----------------------------------------------------------------------------
elek_raw <- stiahni("nrg_pc_204")

print(distinct(elek_raw, nrg_cons))
print(distinct(elek_raw, tax))
print(distinct(elek_raw, currency))

elek <- elek_raw |>
  filter(geo %in% krajiny,
         nrg_cons == "KWH2500-4999",   # pásmo DC
         tax == "I_TAX",               # všetky dane a poplatky
         currency == "EUR") |>
  (\(d) if ("product" %in% names(d)) filter(d, product == "6000") else d)() |>  # 6000 = elektrina
  mutate(rok = na_rok(TIME_PERIOD)) |>
  group_by(geo, rok) |>
  summarise(
    cena_elektriny = mean(values, na.rm = TRUE),   # priemer S1 a S2
    pocet_polrokov = sum(!is.na(values)),          # koľko polrokov bolo k dispozícii
    .groups = "drop"
  ) |>
  mutate(cena_elektriny = ifelse(is.nan(cena_elektriny), NA, cena_elektriny))

# -----------------------------------------------------------------------------
# 3) HDP na obyvateľa v PPS (nama_10_pc) — porovnateľná kúpna sila
# -----------------------------------------------------------------------------
hdp_raw <- stiahni("nama_10_pc")

print(distinct(hdp_raw, unit) |> filter(grepl("PPS", unit)))

hdp <- hdp_raw |>
  filter(geo %in% krajiny,
         na_item == "B1GQ",                     # HDP
         unit == "CP_PPS_EU27_2020_HAB") |>     # bežné ceny, PPS na obyvateľa (EU27=2020)
  mutate(rok = na_rok(TIME_PERIOD)) |>
  select(geo, rok, hdp_pps = values)

# -----------------------------------------------------------------------------
# 3b) H3: ceny pohonných hmôt — HICP, ročný priemer indexu (prc_hicp_aind)
#     CP0722 = palivá a mazivá pre osobné dopravné prostriedky; index 2015 = 100.
#     Index meria ZMENU ceny v krajine, nie absolútnu výšku -> v modeli
#     používame medziročnú zmenu v % (rast_ceny_paliva).
# -----------------------------------------------------------------------------
palivo_raw <- stiahni("prc_hicp_aind",
                      filters = list(coicop = "CP0722", unit = "INX_A_AVG"))

palivo <- palivo_raw |>
  filter(geo %in% krajiny) |>
  mutate(rok = na_rok(TIME_PERIOD)) |>
  select(geo, rok, index_paliva = values) |>
  arrange(geo, rok) |>
  group_by(geo) |>
  mutate(rast_ceny_paliva = 100 * (index_paliva / lag(index_paliva) - 1)) |>  # medziročne v %
  ungroup()

# -----------------------------------------------------------------------------
# 3c) VOLITEĽNÉ: experimentálne údaje o nabíjacích bodoch (Eurostat)
#     Kód datasetu nie je overený -> najprv ho vyhľadáme. Ak sa nič nenájde,
#     skript pokračuje bez neho (H3 sa testuje cez ceny palív).
# -----------------------------------------------------------------------------
nabijanie_hladanie <- tryCatch(search_eurostat("recharging"), error = function(e) NULL)
print(nabijanie_hladanie, width = Inf)   # názov, kód a roky začiatku/konca
# Ak výpis ukáže vhodný dataset, doplňte jeho kód sem a pozrite si pokrytie:
# nab <- stiahni("<KOD>"); nab |> count(geo); range(nab$TIME_PERIOD)

# -----------------------------------------------------------------------------
# 4) Kontrola kľúčov PRED spojením: musia byť unikátne (geo, rok)
# -----------------------------------------------------------------------------
kontrola_klucov <- function(d, meno) {
  dupl <- d |> count(geo, rok) |> filter(n > 1) |> nrow()
  tibble(dataset = meno, riadky = nrow(d), krajiny = n_distinct(d$geo),
         rok_od = min(d$rok), rok_do = max(d$rok), duplicitne_kluce = dupl)
}
pred <- bind_rows(kontrola_klucov(auta, "road_eqr_carpda"),
                  kontrola_klucov(elek, "nrg_pc_204"),
                  kontrola_klucov(hdp,  "nama_10_pc"),
                  kontrola_klucov(palivo, "prc_hicp_aind"))
print(pred)
stopifnot(all(pred$duplicitne_kluce == 0))

# Krajiny, ktoré chýbajú v niektorom datasete (anti_join)
print(anti_join(distinct(auta, geo), distinct(elek, geo), by = "geo"))
print(anti_join(distinct(auta, geo), distinct(hdp,  geo), by = "geo"))

# -----------------------------------------------------------------------------
# 5) Spojenie: inner_join = len krajina-roky, ktoré majú všetky tri zdroje
# -----------------------------------------------------------------------------
data_ev <- auta |>
  inner_join(elek, by = c("geo", "rok")) |>
  inner_join(hdp,  by = c("geo", "rok")) |>
  left_join(palivo, by = c("geo", "rok")) |>   # left: chýbajúci index nemá vyhodiť krajinu
  mutate(eu27 = geo %in% eu27,
         datum_stiahnutia = datum_stiahnutia) |>
  arrange(geo, rok)

# Kontrola PO spojení
po <- kontrola_klucov(data_ev, "spojene")
print(po)
stopifnot(po$duplicitne_kluce == 0)

# -----------------------------------------------------------------------------
# 6) Uloženie snímky: CSV s dátumom (odovzdáva sa) + kópie surových dát (.rds)
# -----------------------------------------------------------------------------
write_csv(data_ev, file.path("data", paste0("ev_data_", datum_stiahnutia, ".csv")))
write_csv(data_ev, file.path("data", "ev_data.csv"))          # stabilný názov pre .qmd
saveRDS(list(auta = auta, elek = elek, hdp = hdp, palivo = palivo, kontrola_pred = pred,
             datum = datum_stiahnutia),
        file.path("data", "zdroje.rds"))                       # pre kontrolu kľúčov v správe

message("Snímka uložená: ", nrow(data_ev), " riadkov, ",
        n_distinct(data_ev$geo), " krajín, roky ",
        min(data_ev$rok), "–", max(data_ev$rok))
