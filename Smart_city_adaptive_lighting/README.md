# Adaptive Lighting Melbourne MATLAB Model

Tento repozitar obsahuje MATLAB model adaptivneho verejneho osvetlenia pre dve ulice z datasetu Melbourne Testbed. Projekt bol pripraveny ako prakticka cast bakalarskej prace na temu hybridnej edge-cloud architektury pre efektivnejsie vyuzitie energie v smart cities.

Model porovnava tri scenare:

- tradicne HPS svietidla zapnute celu noc na maximalny vykon,
- LED svietidla zapnute celu noc na maximalny vykon,
- navrhnuty adaptivny LED rezim, kde lampy nikdy nie su uplne vypnute a neaktivne lampy zostavaju na minimalnom vykone 48 W.

## Vstupne data

Vstupne data vychadzaju z datasetu Transport Activity Counts dostupneho cez Melbourne Testbed:

https://melbournetestbed.opendatasoft.com/explore/dataset/transport-activity-counts/information/

V modeli su pouzite udaje za jul 2025 v nocnom intervale od 17:50 do 07:00 miestneho casu. Data su pripravene v kroku 5 minut a oddelene pre dve ulice:

- `La Trobe St` - zatazenejsia ulica,
- `Drummond St` - menej zatazena lokalna ulica.

## Parametre modelu

Modelovany usek ma dlzku 250 m. Lampy su umiestnene kazdych 25 m, teda na kazdej ulici je 10 lamp. LED lampa ma maximalny vykon 135 W a minimalny vykon 48 W. Pre referencne HPS osvetlenie je pouzity vykon 250 W na zatazenej ulici a 150 W na lokalnej ulici.

Rychlosti objektov v modeli:

- vozidla na La Trobe St: 40 km/h,
- vozidla na Drummond St: 30 km/h,
- chodci: 3 km/h,
- cyklisti a kolobezky pouzivaju rovnaky svetelny profil ako vozidla.

Pri pohybe objektov sa predpoklada, ze 50 % objektov prejde cely 250 m usek a 50 % objektov prejde polovicu useku. Chodec aktivuje jednu lampu na 100 %. Vozidlo, cyklista alebo kolobezka aktivuje profil 25 % - 50 % - 100 % - 50 % - 25 %.

## Spustenie

V MATLAB-e otvor hlavny priecinok projektu a spusti:

```matlab
main_melbourne_july
```

Tento skript vypocita spotrebu energie a vytvori tri grafy v priecinku `outputs_melbourne_july`.

Pre 2D animaciu spusti:

```matlab
main_melbourne_animation
```

Animacia a nahlad sa ulozia do priecinka `outputs_melbourne_animation`.

## Hlavne subory

- `main_melbourne_july.m` - hlavny vypocet spotreby energie a tvorba grafov,
- `main_melbourne_animation.m` - 2D vizualizacia pohybu objektov a zapinania lamp,
- `loadMelbourneLightingContext.m` - nacitanie dat a parametrov modelu,
- `calculateMelbourneLightingResults.m` - vypocet spotreby pre HPS, LED a adaptivny LED scenar,
- `applyAdaptiveLampPattern.m` - aplikacia profilu lamp okolo objektu,
- `summarizeAdaptiveLampState.m` - pomocne zhrnutie stavu lamp.

## Vystupy

Priecinok `outputs_melbourne_july` obsahuje finalne grafy:

- `01_light_on_5min_profile.png` - potreba adaptivneho osvetlenia pocas noci,
- `02_energy_baseline_vs_adaptive.png` - porovnanie spotreby HPS, LED a adaptivneho LED scenara,
- `03_activity_load_5min_profile.png` - dopravna a chodcova zataz ulic,
- `melbourne_july_energy_summary.csv` - ciselny suhrn spotreby energie,
- `melbourne_july_5min_model_profile.csv` - vypocitany 5-minutovy profil modelu.

Priecinok `outputs_melbourne_animation` obsahuje nahlad a video animacie.

## Struktura pre GitHub

V tomto baliku nie su zahrnute pracovné DOCX subory, stare render priecinky, docasne skripty ani starsie verzie obrazkov. Kod, data a finalne vystupy su ponechane tak, aby bolo mozne projekt otvorit a znovu spustit priamo v MATLAB-e.
