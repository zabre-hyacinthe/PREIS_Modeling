## ============================================================
## PREIS-Modeling — tableau de bord R/Shiny (calque de PREIS AI : shinydashboard, carte leaflet par CCR, 6 langues, filtres)
## Sections = objectifs du projet : 1 inventaire | 2 predictions+preuves | 3 convergence | 4 Afrique | 5 modelisateurs | 6 alertes par public | 7 validation historique (7a) et suivi (7b)
## Lancer : shiny::runApp("D:/PREIS_MODEL_TRACKER/dashboard_shiny")   Donnees : data/ (rafraichies par PUBLISH_DATA.bat)
## Statut : prototype de recherche ; etiquettes par regles et relecteurs IA, NON validees par des humains.
## ============================================================
suppressPackageStartupMessages({
  library(shiny); library(shinydashboard); library(dplyr); library(readr); library(tidyr); library(stringr)
  library(ggplot2); library(DT); library(leaflet); library(sf); library(htmltools); library(scales)
})
options(stringsAsFactors = FALSE); sf::sf_use_s2(FALSE)

app_dir <- if (dir.exists("data")) "." else "D:/PREIS_MODEL_TRACKER/dashboard_shiny"
rd <- function(f) {
  p <- file.path(app_dir, "data", f)
  if (!file.exists(p)) return(data.frame())
  suppressMessages(read_csv(p, col_types = cols(.default = col_character()), na = character(), progress = FALSE))
}
nz <- function(d, cols) { for (nm in cols) if (!nm %in% names(d)) d[[nm]] <- ""; d }

reg <- nz(rd("modeling_register.csv"), c("review_status","title","pathogen_v2","model_class_v2","countries_name","geo_scope_v2","evidence_tier","pub_year","url","realization_status","target_year_v2","first_author","last_author","africa_led","no_african_affiliation","author_countries_africa"))
reg$id <- seq_len(nrow(reg)); reg$year <- suppressWarnings(as.integer(as.numeric(reg$pub_year)))
reg$retained <- grepl("^retenu", reg$review_status)
ref <- nz(rd("country_ref.csv"), c("country","iso3","lat","lon","rcc")); ref$lat <- as.numeric(ref$lat); ref$lon <- as.numeric(ref$lon)
alerts <- nz(rd("alert_candidates.csv"), c("title","pathogen","countries","model_class","evidence_tier","priority_level","alert_tier","signal_detail","url","priority_score"))
alerts$score <- suppressWarnings(as.integer(alerts$priority_score))
bt <- nz(rd("backtest_scored.csv"), c("status","verdict","ratio","country","model_class","group_id","point","observed","horizon_days","record_id"))
bt$ratio <- suppressWarnings(as.numeric(bt$ratio)); bt$horizon_days <- suppressWarnings(as.numeric(bt$horizon_days))
btE <- bt %>% filter(status == "evalue")
cov <- rd("convergence_coverage.csv"); prisma <- rd("prisma_flow.csv")
geo <- tryCatch(sf::st_read(file.path(app_dir, "data", "africa.geojson"), quiet = TRUE), error = function(e) NULL)
upd_date <- tryCatch({ x <- trimws(readLines(file.path(app_dir, "data", "last_update.txt"), warn = FALSE, n = 1)); if (grepl("^[0-9]{4}-[0-9]{2}-[0-9]{2}$", x)) as.Date(x) else as.Date(NA) }, error = function(e) as.Date(NA))
if (is.na(upd_date)) upd_date <- tryCatch(as.Date(max(file.mtime(list.files(file.path(app_dir, "data"), full.names = TRUE)))), error = function(e) Sys.Date())
data_stamp <- format(upd_date, "%Y-%m-%d")
upd_txt <- paste(as.integer(format(upd_date, "%d")), month.abb[as.integer(format(upd_date, "%m"))], format(upd_date, "%Y"))   # ex. 29 Nov 2026 (sans dependre de la locale)

rcc_colors <- c(Northern = "#E3A008", Western = "#0F9D58", Central = "#8E44AD", Eastern = "#0072B2", Southern = "#B3261E")   # palette identique a PREIS Polio
VCOL <- c("confirmee" = "#1A5632", "partiellement confirmee" = "#F0B323", "infirmee" = "#C0392B")
LVLN <- c(high = 3, medium = 2, low = 1)
AUD <- list(africa_cdc = list(t = c("immediate","weekly","monthly"), l = "medium"), moh = list(t = c("immediate","weekly"), l = "medium"),
            rcc = list(t = c("immediate","weekly"), l = "medium"), partner = list(t = c("weekly","monthly"), l = "medium"), analyst = list(t = c("immediate","weekly","monthly"), l = "low"))
CAV  <- "Labels come from rules and AI reviewers and have NOT been validated by humans; one line is a publication, not an outbreak and not a recommendation."
NOTE_DATA <- "Disease names, model types and statuses are translated; country names are shown in English."
cho <- function(x) c("All", sort(unique(x[nzchar(x) & !is.na(x)])))
## >>> LABELS (genere par make_labels.py : ne pas editer a la main ; traductions provisoires a relire par des locuteurs natifs)
LANGS <- c("en", "fr", "pt", "es", "ar", "sw")
TRX <- list(
  en = c("VIH/sida" = "HIV/AIDS",
    "Paludisme" = "Malaria",
    "COVID-19" = "COVID-19",
    "Non pr\u00e9cis\u00e9 (infectieux g\u00e9n\u00e9rique)" = "Unspecified (generic infectious)",
    "Tuberculose" = "Tuberculosis",
    "Ebola / filovirus" = "Ebola / filovirus",
    "H\u00e9patites" = "Hepatitis",
    "Fi\u00e8vre de la vall\u00e9e du Rift" = "Rift Valley fever",
    "Schistosomiase" = "Schistosomiasis",
    "Grippe" = "Influenza",
    "Chol\u00e9ra" = "Cholera",
    "Mpox" = "Mpox",
    "Trypanosomiase" = "Trypanosomiasis",
    "Lassa" = "Lassa fever",
    "Typho\u00efde" = "Typhoid",
    "Helminthiases" = "Helminthiases",
    "M\u00e9ningite" = "Meningitis",
    "Dengue" = "Dengue",
    "Rougeole" = "Measles",
    "Polio" = "Polio",
    "Leishmaniose" = "Leishmaniasis",
    "Rage" = "Rabies",
    "Fi\u00e8vre jaune" = "Yellow fever",
    "Chikungunya" = "Chikungunya",
    "Zika" = "Zika",
    "R\u00e9sistance antimicrobienne" = "Antimicrobial resistance",
    "Peste" = "Plague",
    "HPV" = "HPV",
    "Fi\u00e8vre CCHF" = "Crimean-Congo haemorrhagic fever (CCHF)",
    "VRS" = "RSV",
    "Infections respiratoires" = "Respiratory infections",
    "Filariose lymphatique" = "Lymphatic filariasis",
    "Coqueluche" = "Whooping cough",
    "Onchocercose" = "Onchocerciasis",
    "Anthrax" = "Anthrax",
    "Dipht\u00e9rie" = "Diphtheria",
    "Trachome" = "Trachoma",
    "Compartimental / m\u00e9caniste" = "Compartmental / mechanistic",
    "S\u00e9ries temporelles / pr\u00e9vision" = "Time series / forecasting",
    "Apprentissage automatique / IA" = "Machine learning / AI",
    "Simulation / sc\u00e9narios" = "Simulation / scenarios",
    "Agent / individu-centr\u00e9" = "Agent-based / individual-based",
    "\u00c9conomique / d\u00e9cisionnel" = "Economic / decision-analytic",
    "R\u00e9gression / pr\u00e9diction statistique" = "Regression / statistical prediction",
    "Phylodynamique / g\u00e9nomique" = "Phylodynamic / genomic",
    "Spatial / cartographie du risque" = "Spatial / risk mapping",
    "Projection de charge / tendances" = "Burden projection / trends",
    "national" = "National",
    "r\u00e9gional/continental" = "Regional/continental",
    "multi-pays" = "Multi-country",
    "mondial" = "Global",
    "non applicable" = "Not applicable",
    "en attente (ann\u00e9e cible future)" = "Pending (future target year)",
    "\u00e0 v\u00e9rifier (ann\u00e9e cible atteinte)" = "To verify (target year reached)",
    "1 Target in the future: to verify later" = "1 Target in the future: to verify later",
    "2 Target year reached: verify now" = "2 Target year reached: verify now",
    "3 No target year: not time-bound" = "3 No target year: not time-bound",
    "Led from Africa (first or last author)" = "Led from Africa (first or last author)",
    "African co-author only" = "African co-author only",
    "No African affiliation" = "No African affiliation",
    "Unknown" = "Unknown",
    "isol\u00e9" = "Isolated",
    "couverture partielle" = "Partial coverage",
    "couverture solide" = "Solid coverage",
    "1 \u00e9tude" = "1 study",
    "confirmee" = "Confirmed",
    "partiellement confirmee" = "Partially confirmed",
    "infirmee" = "Refuted",
    "Enregistrements identifi\u00e9s (Europe PMC, PubMed, 2015 \u00e0 aujourd'hui, sans pr\u00e9prints)" = "Records identified (Europe PMC, PubMed, 2015 to date, no preprints)",
    "Doublons retir\u00e9s" = "Duplicates removed",
    "Enregistrements examin\u00e9s" = "Records screened",
    "E2 retract\u00e9e" = "E2 retracted",
    "E7 revue ou revue syst\u00e9matique (\u00e0 part, tier T1)" = "E7 review or systematic review (kept apart, tier T1)",
    "E6 commentaire, \u00e9ditorial, lettre, actualit\u00e9" = "E6 commentary, editorial, letter, news",
    "E9 r\u00e9sum\u00e9 absent ou inexploitable" = "E9 abstract missing or unusable",
    "E4 sans cadre africain" = "E4 no African setting",
    "E3 maladie non infectieuse" = "E3 non-infectious disease",
    "E5 pas de mod\u00e8le pr\u00e9dictif d\u00e9tect\u00e9" = "E5 no predictive model detected",
    "Domaine ou mod\u00e8le \u00e0 confirmer par un humain (file de revue)" = "Domain or model to be confirmed by a human (review queue)",
    "\u00c9tudes incluses (r\u00e8gles, non valid\u00e9 humain)" = "Studies included (rules, not human-validated)",
    "All" = "All",
    "Studies" = "Studies",
    "Studies with an author affiliated here: " = "Studies with an author affiliated here: ",
    "RCC" = "RCC",
    "Unspecified" = "Unspecified",
    "Northern" = "Northern",
    "Western" = "Western",
    "Central" = "Central",
    "Eastern" = "Eastern",
    "Southern" = "Southern",
    "high" = "High priority",
    "medium" = "Medium priority",
    "low" = "Low priority",
    "immediate" = "Immediate",
    "weekly" = "Weekly",
    "monthly" = "Monthly",
    "africa_cdc" = "Africa CDC",
    "moh" = "Ministries of Health",
    "rcc" = "Regional Collaborating Centres (RCC)",
    "partner" = "Partners",
    "analyst" = "Analysts"),
  fr = c("VIH/sida" = "VIH/sida",
    "Paludisme" = "Paludisme",
    "COVID-19" = "COVID-19",
    "Non pr\u00e9cis\u00e9 (infectieux g\u00e9n\u00e9rique)" = "Non pr\u00e9cis\u00e9 (infectieux g\u00e9n\u00e9rique)",
    "Tuberculose" = "Tuberculose",
    "Ebola / filovirus" = "Ebola / filovirus",
    "H\u00e9patites" = "H\u00e9patites",
    "Fi\u00e8vre de la vall\u00e9e du Rift" = "Fi\u00e8vre de la vall\u00e9e du Rift",
    "Schistosomiase" = "Schistosomiase",
    "Grippe" = "Grippe",
    "Chol\u00e9ra" = "Chol\u00e9ra",
    "Mpox" = "Mpox",
    "Trypanosomiase" = "Trypanosomiase",
    "Lassa" = "Lassa",
    "Typho\u00efde" = "Typho\u00efde",
    "Helminthiases" = "Helminthiases",
    "M\u00e9ningite" = "M\u00e9ningite",
    "Dengue" = "Dengue",
    "Rougeole" = "Rougeole",
    "Polio" = "Polio",
    "Leishmaniose" = "Leishmaniose",
    "Rage" = "Rage",
    "Fi\u00e8vre jaune" = "Fi\u00e8vre jaune",
    "Chikungunya" = "Chikungunya",
    "Zika" = "Zika",
    "R\u00e9sistance antimicrobienne" = "R\u00e9sistance antimicrobienne",
    "Peste" = "Peste",
    "HPV" = "HPV",
    "Fi\u00e8vre CCHF" = "Fi\u00e8vre CCHF",
    "VRS" = "VRS",
    "Infections respiratoires" = "Infections respiratoires",
    "Filariose lymphatique" = "Filariose lymphatique",
    "Coqueluche" = "Coqueluche",
    "Onchocercose" = "Onchocercose",
    "Anthrax" = "Anthrax",
    "Dipht\u00e9rie" = "Dipht\u00e9rie",
    "Trachome" = "Trachome",
    "Compartimental / m\u00e9caniste" = "Compartimental / m\u00e9caniste",
    "S\u00e9ries temporelles / pr\u00e9vision" = "S\u00e9ries temporelles / pr\u00e9vision",
    "Apprentissage automatique / IA" = "Apprentissage automatique / IA",
    "Simulation / sc\u00e9narios" = "Simulation / sc\u00e9narios",
    "Agent / individu-centr\u00e9" = "Agent / individu-centr\u00e9",
    "\u00c9conomique / d\u00e9cisionnel" = "\u00c9conomique / d\u00e9cisionnel",
    "R\u00e9gression / pr\u00e9diction statistique" = "R\u00e9gression / pr\u00e9diction statistique",
    "Phylodynamique / g\u00e9nomique" = "Phylodynamique / g\u00e9nomique",
    "Spatial / cartographie du risque" = "Spatial / cartographie du risque",
    "Projection de charge / tendances" = "Projection de charge / tendances",
    "national" = "national",
    "r\u00e9gional/continental" = "r\u00e9gional/continental",
    "multi-pays" = "multi-pays",
    "mondial" = "mondial",
    "non applicable" = "non applicable",
    "en attente (ann\u00e9e cible future)" = "en attente (ann\u00e9e cible future)",
    "\u00e0 v\u00e9rifier (ann\u00e9e cible atteinte)" = "\u00e0 v\u00e9rifier (ann\u00e9e cible atteinte)",
    "1 Target in the future: to verify later" = "1 Cible dans le futur : \u00e0 v\u00e9rifier plus tard",
    "2 Target year reached: verify now" = "2 Ann\u00e9e cible atteinte : \u00e0 v\u00e9rifier maintenant",
    "3 No target year: not time-bound" = "3 Pas d'ann\u00e9e cible : non dat\u00e9",
    "Led from Africa (first or last author)" = "Men\u00e9es depuis l'Afrique (premier ou dernier auteur)",
    "African co-author only" = "Coauteur africain seulement",
    "No African affiliation" = "Aucune affiliation africaine",
    "Unknown" = "Inconnu",
    "isol\u00e9" = "isol\u00e9",
    "couverture partielle" = "couverture partielle",
    "couverture solide" = "couverture solide",
    "1 \u00e9tude" = "1 \u00e9tude",
    "confirmee" = "Confirm\u00e9e",
    "partiellement confirmee" = "Partiellement confirm\u00e9e",
    "infirmee" = "Infirm\u00e9e",
    "Enregistrements identifi\u00e9s (Europe PMC, PubMed, 2015 \u00e0 aujourd'hui, sans pr\u00e9prints)" = "Enregistrements identifi\u00e9s (Europe PMC, PubMed, 2015 \u00e0 aujourd'hui, sans pr\u00e9prints)",
    "Doublons retir\u00e9s" = "Doublons retir\u00e9s",
    "Enregistrements examin\u00e9s" = "Enregistrements examin\u00e9s",
    "E2 retract\u00e9e" = "E2 retract\u00e9e",
    "E7 revue ou revue syst\u00e9matique (\u00e0 part, tier T1)" = "E7 revue ou revue syst\u00e9matique (\u00e0 part, tier T1)",
    "E6 commentaire, \u00e9ditorial, lettre, actualit\u00e9" = "E6 commentaire, \u00e9ditorial, lettre, actualit\u00e9",
    "E9 r\u00e9sum\u00e9 absent ou inexploitable" = "E9 r\u00e9sum\u00e9 absent ou inexploitable",
    "E4 sans cadre africain" = "E4 sans cadre africain",
    "E3 maladie non infectieuse" = "E3 maladie non infectieuse",
    "E5 pas de mod\u00e8le pr\u00e9dictif d\u00e9tect\u00e9" = "E5 pas de mod\u00e8le pr\u00e9dictif d\u00e9tect\u00e9",
    "Domaine ou mod\u00e8le \u00e0 confirmer par un humain (file de revue)" = "Domaine ou mod\u00e8le \u00e0 confirmer par un humain (file de revue)",
    "\u00c9tudes incluses (r\u00e8gles, non valid\u00e9 humain)" = "\u00c9tudes incluses (r\u00e8gles, non valid\u00e9 humain)",
    "All" = "Tous",
    "Studies" = "\u00c9tudes",
    "Studies with an author affiliated here: " = "\u00c9tudes avec un auteur affili\u00e9 ici : ",
    "RCC" = "CCR",
    "Unspecified" = "Non pr\u00e9cis\u00e9",
    "Northern" = "Nord",
    "Western" = "Ouest",
    "Central" = "Centre",
    "Eastern" = "Est",
    "Southern" = "Sud",
    "high" = "Priorit\u00e9 haute",
    "medium" = "Priorit\u00e9 moyenne",
    "low" = "Priorit\u00e9 basse",
    "immediate" = "Imm\u00e9diat",
    "weekly" = "Hebdomadaire",
    "monthly" = "Mensuel",
    "africa_cdc" = "Africa CDC",
    "moh" = "Minist\u00e8res de la sant\u00e9",
    "rcc" = "Centres de collaboration r\u00e9gionaux (CCR)",
    "partner" = "Partenaires",
    "analyst" = "Analystes"),
  pt = c("VIH/sida" = "VIH/sida",
    "Paludisme" = "Mal\u00e1ria",
    "COVID-19" = "COVID-19",
    "Non pr\u00e9cis\u00e9 (infectieux g\u00e9n\u00e9rique)" = "N\u00e3o especificado (infecioso gen\u00e9rico)",
    "Tuberculose" = "Tuberculose",
    "Ebola / filovirus" = "Ebola / filov\u00edrus",
    "H\u00e9patites" = "Hepatites",
    "Fi\u00e8vre de la vall\u00e9e du Rift" = "Febre do Vale do Rift",
    "Schistosomiase" = "Esquistossomose",
    "Grippe" = "Gripe",
    "Chol\u00e9ra" = "C\u00f3lera",
    "Mpox" = "Mpox",
    "Trypanosomiase" = "Tripanossom\u00edase",
    "Lassa" = "Febre de Lassa",
    "Typho\u00efde" = "Febre tifoide",
    "Helminthiases" = "Helmint\u00edases",
    "M\u00e9ningite" = "Meningite",
    "Dengue" = "Dengue",
    "Rougeole" = "Sarampo",
    "Polio" = "Poliomielite",
    "Leishmaniose" = "Leishmaniose",
    "Rage" = "Raiva",
    "Fi\u00e8vre jaune" = "Febre amarela",
    "Chikungunya" = "Chikungunya",
    "Zika" = "Zika",
    "R\u00e9sistance antimicrobienne" = "Resist\u00eancia antimicrobiana",
    "Peste" = "Peste",
    "HPV" = "HPV",
    "Fi\u00e8vre CCHF" = "Febre hemorr\u00e1gica da Crimeia-Congo (CCHF)",
    "VRS" = "VSR",
    "Infections respiratoires" = "Infe\u00e7\u00f5es respirat\u00f3rias",
    "Filariose lymphatique" = "Filariose linf\u00e1tica",
    "Coqueluche" = "Tosse convulsa",
    "Onchocercose" = "Oncocercose",
    "Anthrax" = "Antraz",
    "Dipht\u00e9rie" = "Difteria",
    "Trachome" = "Tracoma",
    "Compartimental / m\u00e9caniste" = "Compartimental / mecanicista",
    "S\u00e9ries temporelles / pr\u00e9vision" = "S\u00e9ries temporais / previs\u00e3o",
    "Apprentissage automatique / IA" = "Aprendizagem autom\u00e1tica / IA",
    "Simulation / sc\u00e9narios" = "Simula\u00e7\u00e3o / cen\u00e1rios",
    "Agent / individu-centr\u00e9" = "Baseado em agentes / individual",
    "\u00c9conomique / d\u00e9cisionnel" = "Econ\u00f3mico / decis\u00f3rio",
    "R\u00e9gression / pr\u00e9diction statistique" = "Regress\u00e3o / previs\u00e3o estat\u00edstica",
    "Phylodynamique / g\u00e9nomique" = "Filodin\u00e2mica / gen\u00f3mica",
    "Spatial / cartographie du risque" = "Espacial / mapeamento do risco",
    "Projection de charge / tendances" = "Proje\u00e7\u00e3o da carga / tend\u00eancias",
    "national" = "Nacional",
    "r\u00e9gional/continental" = "Regional/continental",
    "multi-pays" = "V\u00e1rios pa\u00edses",
    "mondial" = "Mundial",
    "non applicable" = "N\u00e3o aplic\u00e1vel",
    "en attente (ann\u00e9e cible future)" = "Pendente (ano-alvo futuro)",
    "\u00e0 v\u00e9rifier (ann\u00e9e cible atteinte)" = "A verificar (ano-alvo atingido)",
    "1 Target in the future: to verify later" = "1 Alvo no futuro: a verificar mais tarde",
    "2 Target year reached: verify now" = "2 Ano-alvo atingido: verificar agora",
    "3 No target year: not time-bound" = "3 Sem ano-alvo: sem prazo",
    "Led from Africa (first or last author)" = "Lideradas a partir de \u00c1frica (primeiro ou \u00faltimo autor)",
    "African co-author only" = "Apenas coautor africano",
    "No African affiliation" = "Nenhuma afilia\u00e7\u00e3o africana",
    "Unknown" = "Desconhecido",
    "isol\u00e9" = "Isolado",
    "couverture partielle" = "Cobertura parcial",
    "couverture solide" = "Cobertura s\u00f3lida",
    "1 \u00e9tude" = "1 estudo",
    "confirmee" = "Confirmada",
    "partiellement confirmee" = "Parcialmente confirmada",
    "infirmee" = "Refutada",
    "Enregistrements identifi\u00e9s (Europe PMC, PubMed, 2015 \u00e0 aujourd'hui, sans pr\u00e9prints)" = "Registos identificados (Europe PMC, PubMed, 2015 at\u00e9 hoje, sem preprints)",
    "Doublons retir\u00e9s" = "Duplicados removidos",
    "Enregistrements examin\u00e9s" = "Registos examinados",
    "E2 retract\u00e9e" = "E2 retratada",
    "E7 revue ou revue syst\u00e9matique (\u00e0 part, tier T1)" = "E7 revis\u00e3o ou revis\u00e3o sistem\u00e1tica (\u00e0 parte, n\u00edvel T1)",
    "E6 commentaire, \u00e9ditorial, lettre, actualit\u00e9" = "E6 coment\u00e1rio, editorial, carta, not\u00edcia",
    "E9 r\u00e9sum\u00e9 absent ou inexploitable" = "E9 resumo ausente ou inutiliz\u00e1vel",
    "E4 sans cadre africain" = "E4 sem contexto africano",
    "E3 maladie non infectieuse" = "E3 doen\u00e7a n\u00e3o infeciosa",
    "E5 pas de mod\u00e8le pr\u00e9dictif d\u00e9tect\u00e9" = "E5 nenhum modelo preditivo detetado",
    "Domaine ou mod\u00e8le \u00e0 confirmer par un humain (file de revue)" = "Dom\u00ednio ou modelo a confirmar por um humano (fila de revis\u00e3o)",
    "\u00c9tudes incluses (r\u00e8gles, non valid\u00e9 humain)" = "Estudos inclu\u00eddos (regras, sem valida\u00e7\u00e3o humana)",
    "All" = "Todos",
    "Studies" = "Estudos",
    "Studies with an author affiliated here: " = "Estudos com um autor afiliado aqui: ",
    "RCC" = "CCR",
    "Unspecified" = "N\u00e3o especificado",
    "Northern" = "Norte",
    "Western" = "Oeste",
    "Central" = "Centro",
    "Eastern" = "Leste",
    "Southern" = "Sul",
    "high" = "Prioridade alta",
    "medium" = "Prioridade m\u00e9dia",
    "low" = "Prioridade baixa",
    "immediate" = "Imediato",
    "weekly" = "Semanal",
    "monthly" = "Mensal",
    "africa_cdc" = "Africa CDC",
    "moh" = "Minist\u00e9rios da Sa\u00fade",
    "rcc" = "Centros de Colabora\u00e7\u00e3o Regionais (CCR)",
    "partner" = "Parceiros",
    "analyst" = "Analistas"),
  es = c("VIH/sida" = "VIH/sida",
    "Paludisme" = "Paludismo",
    "COVID-19" = "COVID-19",
    "Non pr\u00e9cis\u00e9 (infectieux g\u00e9n\u00e9rique)" = "No especificado (infeccioso gen\u00e9rico)",
    "Tuberculose" = "Tuberculosis",
    "Ebola / filovirus" = "\u00c9bola / filovirus",
    "H\u00e9patites" = "Hepatitis",
    "Fi\u00e8vre de la vall\u00e9e du Rift" = "Fiebre del Valle del Rift",
    "Schistosomiase" = "Esquistosomiasis",
    "Grippe" = "Gripe",
    "Chol\u00e9ra" = "C\u00f3lera",
    "Mpox" = "Mpox",
    "Trypanosomiase" = "Tripanosomiasis",
    "Lassa" = "Fiebre de Lassa",
    "Typho\u00efde" = "Fiebre tifoidea",
    "Helminthiases" = "Helmintiasis",
    "M\u00e9ningite" = "Meningitis",
    "Dengue" = "Dengue",
    "Rougeole" = "Sarampi\u00f3n",
    "Polio" = "Poliomielitis",
    "Leishmaniose" = "Leishmaniasis",
    "Rage" = "Rabia",
    "Fi\u00e8vre jaune" = "Fiebre amarilla",
    "Chikungunya" = "Chikungunya",
    "Zika" = "Zika",
    "R\u00e9sistance antimicrobienne" = "Resistencia a los antimicrobianos",
    "Peste" = "Peste",
    "HPV" = "VPH",
    "Fi\u00e8vre CCHF" = "Fiebre hemorr\u00e1gica de Crimea-Congo (CCHF)",
    "VRS" = "VRS",
    "Infections respiratoires" = "Infecciones respiratorias",
    "Filariose lymphatique" = "Filariasis linf\u00e1tica",
    "Coqueluche" = "Tos ferina",
    "Onchocercose" = "Oncocercosis",
    "Anthrax" = "\u00c1ntrax",
    "Dipht\u00e9rie" = "Difteria",
    "Trachome" = "Tracoma",
    "Compartimental / m\u00e9caniste" = "Compartimental / mecanicista",
    "S\u00e9ries temporelles / pr\u00e9vision" = "Series temporales / pron\u00f3stico",
    "Apprentissage automatique / IA" = "Aprendizaje autom\u00e1tico / IA",
    "Simulation / sc\u00e9narios" = "Simulaci\u00f3n / escenarios",
    "Agent / individu-centr\u00e9" = "Basado en agentes / individuos",
    "\u00c9conomique / d\u00e9cisionnel" = "Econ\u00f3mico / de decisi\u00f3n",
    "R\u00e9gression / pr\u00e9diction statistique" = "Regresi\u00f3n / predicci\u00f3n estad\u00edstica",
    "Phylodynamique / g\u00e9nomique" = "Filodin\u00e1mica / gen\u00f3mica",
    "Spatial / cartographie du risque" = "Espacial / mapeo del riesgo",
    "Projection de charge / tendances" = "Proyecci\u00f3n de la carga / tendencias",
    "national" = "Nacional",
    "r\u00e9gional/continental" = "Regional/continental",
    "multi-pays" = "Varios pa\u00edses",
    "mondial" = "Mundial",
    "non applicable" = "No aplicable",
    "en attente (ann\u00e9e cible future)" = "Pendiente (a\u00f1o objetivo futuro)",
    "\u00e0 v\u00e9rifier (ann\u00e9e cible atteinte)" = "Por verificar (a\u00f1o objetivo alcanzado)",
    "1 Target in the future: to verify later" = "1 Objetivo en el futuro: por verificar m\u00e1s adelante",
    "2 Target year reached: verify now" = "2 A\u00f1o objetivo alcanzado: verificar ahora",
    "3 No target year: not time-bound" = "3 Sin a\u00f1o objetivo: sin plazo",
    "Led from Africa (first or last author)" = "Lideradas desde \u00c1frica (primer o \u00faltimo autor)",
    "African co-author only" = "Solo coautor africano",
    "No African affiliation" = "Ninguna afiliaci\u00f3n africana",
    "Unknown" = "Desconocido",
    "isol\u00e9" = "Aislado",
    "couverture partielle" = "Cobertura parcial",
    "couverture solide" = "Cobertura s\u00f3lida",
    "1 \u00e9tude" = "1 estudio",
    "confirmee" = "Confirmada",
    "partiellement confirmee" = "Parcialmente confirmada",
    "infirmee" = "Refutada",
    "Enregistrements identifi\u00e9s (Europe PMC, PubMed, 2015 \u00e0 aujourd'hui, sans pr\u00e9prints)" = "Registros identificados (Europe PMC, PubMed, 2015 hasta hoy, sin preprints)",
    "Doublons retir\u00e9s" = "Duplicados eliminados",
    "Enregistrements examin\u00e9s" = "Registros examinados",
    "E2 retract\u00e9e" = "E2 retractada",
    "E7 revue ou revue syst\u00e9matique (\u00e0 part, tier T1)" = "E7 revisi\u00f3n o revisi\u00f3n sistem\u00e1tica (aparte, nivel T1)",
    "E6 commentaire, \u00e9ditorial, lettre, actualit\u00e9" = "E6 comentario, editorial, carta, noticia",
    "E9 r\u00e9sum\u00e9 absent ou inexploitable" = "E9 resumen ausente o inutilizable",
    "E4 sans cadre africain" = "E4 sin contexto africano",
    "E3 maladie non infectieuse" = "E3 enfermedad no infecciosa",
    "E5 pas de mod\u00e8le pr\u00e9dictif d\u00e9tect\u00e9" = "E5 ning\u00fan modelo predictivo detectado",
    "Domaine ou mod\u00e8le \u00e0 confirmer par un humain (file de revue)" = "\u00c1mbito o modelo por confirmar por una persona (cola de revisi\u00f3n)",
    "\u00c9tudes incluses (r\u00e8gles, non valid\u00e9 humain)" = "Estudios incluidos (reglas, sin validaci\u00f3n humana)",
    "All" = "Todos",
    "Studies" = "Estudios",
    "Studies with an author affiliated here: " = "Estudios con un autor afiliado aqu\u00ed: ",
    "RCC" = "CCR",
    "Unspecified" = "No especificado",
    "Northern" = "Norte",
    "Western" = "Occidente",
    "Central" = "Centro",
    "Eastern" = "Este",
    "Southern" = "Sur",
    "high" = "Prioridad alta",
    "medium" = "Prioridad media",
    "low" = "Prioridad baja",
    "immediate" = "Inmediato",
    "weekly" = "Semanal",
    "monthly" = "Mensual",
    "africa_cdc" = "Africa CDC",
    "moh" = "Ministerios de Salud",
    "rcc" = "Centros de Colaboraci\u00f3n Regionales (CCR)",
    "partner" = "Socios",
    "analyst" = "Analistas"),
  ar = c("VIH/sida" = "\u0641\u064a\u0631\u0648\u0633 \u0646\u0642\u0635 \u0627\u0644\u0645\u0646\u0627\u0639\u0629 \u0627\u0644\u0628\u0634\u0631\u064a\u0629/\u0627\u0644\u0625\u064a\u062f\u0632",
    "Paludisme" = "\u0627\u0644\u0645\u0644\u0627\u0631\u064a\u0627",
    "COVID-19" = "\u0643\u0648\u0641\u064a\u062f-19",
    "Non pr\u00e9cis\u00e9 (infectieux g\u00e9n\u00e9rique)" = "\u063a\u064a\u0631 \u0645\u062d\u062f\u062f (\u0645\u0631\u0636 \u0645\u0639\u062f\u064d \u0639\u0627\u0645)",
    "Tuberculose" = "\u0627\u0644\u0633\u0644",
    "Ebola / filovirus" = "\u0625\u064a\u0628\u0648\u0644\u0627 / \u0641\u064a\u0631\u0648\u0633\u0627\u062a \u0641\u064a\u0644\u0648",
    "H\u00e9patites" = "\u0627\u0644\u062a\u0647\u0627\u0628\u0627\u062a \u0627\u0644\u0643\u0628\u062f",
    "Fi\u00e8vre de la vall\u00e9e du Rift" = "\u062d\u0645\u0649 \u0627\u0644\u0648\u0627\u062f\u064a \u0627\u0644\u0645\u062a\u0635\u062f\u0639",
    "Schistosomiase" = "\u0627\u0644\u0628\u0644\u0647\u0627\u0631\u0633\u064a\u0627",
    "Grippe" = "\u0627\u0644\u0625\u0646\u0641\u0644\u0648\u0646\u0632\u0627",
    "Chol\u00e9ra" = "\u0627\u0644\u0643\u0648\u0644\u064a\u0631\u0627",
    "Mpox" = "\u062c\u062f\u0631\u064a \u0627\u0644\u0642\u0631\u062f\u0629 (Mpox)",
    "Trypanosomiase" = "\u062f\u0627\u0621 \u0627\u0644\u0645\u062b\u0642\u0628\u064a\u0627\u062a",
    "Lassa" = "\u062d\u0645\u0649 \u0644\u0627\u0633\u0627",
    "Typho\u00efde" = "\u062d\u0645\u0649 \u0627\u0644\u062a\u064a\u0641\u0648\u0626\u064a\u062f",
    "Helminthiases" = "\u062f\u0627\u0621 \u0627\u0644\u062f\u064a\u062f\u0627\u0646 \u0627\u0644\u0637\u0641\u064a\u0644\u064a\u0629",
    "M\u00e9ningite" = "\u0627\u0644\u062a\u0647\u0627\u0628 \u0627\u0644\u0633\u062d\u0627\u064a\u0627",
    "Dengue" = "\u062d\u0645\u0649 \u0627\u0644\u0636\u0646\u0643",
    "Rougeole" = "\u0627\u0644\u062d\u0635\u0628\u0629",
    "Polio" = "\u0634\u0644\u0644 \u0627\u0644\u0623\u0637\u0641\u0627\u0644",
    "Leishmaniose" = "\u0627\u0644\u0644\u064a\u0634\u0645\u0627\u0646\u064a\u0627\u062a",
    "Rage" = "\u062f\u0627\u0621 \u0627\u0644\u0643\u0644\u0628",
    "Fi\u00e8vre jaune" = "\u0627\u0644\u062d\u0645\u0649 \u0627\u0644\u0635\u0641\u0631\u0627\u0621",
    "Chikungunya" = "\u0634\u064a\u0643\u0648\u0646\u063a\u0648\u0646\u064a\u0627",
    "Zika" = "\u0632\u064a\u0643\u0627",
    "R\u00e9sistance antimicrobienne" = "\u0645\u0642\u0627\u0648\u0645\u0629 \u0645\u0636\u0627\u062f\u0627\u062a \u0627\u0644\u0645\u064a\u0643\u0631\u0648\u0628\u0627\u062a",
    "Peste" = "\u0627\u0644\u0637\u0627\u0639\u0648\u0646",
    "HPV" = "\u0641\u064a\u0631\u0648\u0633 \u0627\u0644\u0648\u0631\u0645 \u0627\u0644\u062d\u0644\u064a\u0645\u064a \u0627\u0644\u0628\u0634\u0631\u064a",
    "Fi\u00e8vre CCHF" = "\u062d\u0645\u0649 \u0627\u0644\u0642\u0631\u0645 \u0648\u0627\u0644\u0643\u0648\u0646\u063a\u0648 \u0627\u0644\u0646\u0632\u0641\u064a\u0629",
    "VRS" = "\u0627\u0644\u0641\u064a\u0631\u0648\u0633 \u0627\u0644\u0645\u062e\u0644\u0648\u064a \u0627\u0644\u062a\u0646\u0641\u0633\u064a",
    "Infections respiratoires" = "\u0639\u062f\u0648\u0649 \u0627\u0644\u062c\u0647\u0627\u0632 \u0627\u0644\u062a\u0646\u0641\u0633\u064a",
    "Filariose lymphatique" = "\u062f\u0627\u0621 \u0627\u0644\u0641\u064a\u0644\u0627\u0631\u064a\u0627\u062a \u0627\u0644\u0644\u0645\u0641\u064a",
    "Coqueluche" = "\u0627\u0644\u0633\u0639\u0627\u0644 \u0627\u0644\u062f\u064a\u0643\u064a",
    "Onchocercose" = "\u062f\u0627\u0621 \u0643\u0644\u0627\u0628\u064a\u0629 \u0627\u0644\u0630\u0646\u0628",
    "Anthrax" = "\u0627\u0644\u062c\u0645\u0631\u0629 \u0627\u0644\u062e\u0628\u064a\u062b\u0629",
    "Dipht\u00e9rie" = "\u0627\u0644\u062e\u0646\u0627\u0642 (\u0627\u0644\u062f\u0641\u062a\u064a\u0631\u064a\u0627)",
    "Trachome" = "\u0627\u0644\u062a\u0631\u0627\u062e\u0648\u0645\u0627",
    "Compartimental / m\u00e9caniste" = "\u062d\u064f\u062c\u064a\u0631\u064a / \u0622\u0644\u064a (\u0645\u064a\u0643\u0627\u0646\u064a\u0643\u064a)",
    "S\u00e9ries temporelles / pr\u00e9vision" = "\u0627\u0644\u0633\u0644\u0627\u0633\u0644 \u0627\u0644\u0632\u0645\u0646\u064a\u0629 / \u0627\u0644\u062a\u0646\u0628\u0624",
    "Apprentissage automatique / IA" = "\u0627\u0644\u062a\u0639\u0644\u0645 \u0627\u0644\u0622\u0644\u064a / \u0627\u0644\u0630\u0643\u0627\u0621 \u0627\u0644\u0627\u0635\u0637\u0646\u0627\u0639\u064a",
    "Simulation / sc\u00e9narios" = "\u0627\u0644\u0645\u062d\u0627\u0643\u0627\u0629 / \u0627\u0644\u0633\u064a\u0646\u0627\u0631\u064a\u0648\u0647\u0627\u062a",
    "Agent / individu-centr\u00e9" = "\u0642\u0627\u0626\u0645 \u0639\u0644\u0649 \u0627\u0644\u0648\u0643\u0644\u0627\u0621 / \u0627\u0644\u0623\u0641\u0631\u0627\u062f",
    "\u00c9conomique / d\u00e9cisionnel" = "\u0627\u0642\u062a\u0635\u0627\u062f\u064a / \u062f\u0627\u0639\u0645 \u0644\u0644\u0642\u0631\u0627\u0631",
    "R\u00e9gression / pr\u00e9diction statistique" = "\u0627\u0644\u0627\u0646\u062d\u062f\u0627\u0631 / \u0627\u0644\u062a\u0646\u0628\u0624 \u0627\u0644\u0625\u062d\u0635\u0627\u0626\u064a",
    "Phylodynamique / g\u00e9nomique" = "\u0627\u0644\u062f\u064a\u0646\u0627\u0645\u064a\u0627\u062a \u0627\u0644\u062a\u0637\u0648\u0631\u064a\u0629 / \u0627\u0644\u062c\u064a\u0646\u0648\u0645\u064a\u0629",
    "Spatial / cartographie du risque" = "\u0645\u0643\u0627\u0646\u064a / \u0631\u0633\u0645 \u062e\u0631\u0627\u0626\u0637 \u0627\u0644\u0645\u062e\u0627\u0637\u0631",
    "Projection de charge / tendances" = "\u062a\u0648\u0642\u0639 \u0627\u0644\u0639\u0628\u0621 / \u0627\u0644\u0627\u062a\u062c\u0627\u0647\u0627\u062a",
    "national" = "\u0648\u0637\u0646\u064a",
    "r\u00e9gional/continental" = "\u0625\u0642\u0644\u064a\u0645\u064a/\u0642\u0627\u0631\u064a",
    "multi-pays" = "\u0645\u062a\u0639\u062f\u062f \u0627\u0644\u0628\u0644\u062f\u0627\u0646",
    "mondial" = "\u0639\u0627\u0644\u0645\u064a",
    "non applicable" = "\u0644\u0627 \u064a\u0646\u0637\u0628\u0642",
    "en attente (ann\u00e9e cible future)" = "\u0642\u064a\u062f \u0627\u0644\u0627\u0646\u062a\u0638\u0627\u0631 (\u0633\u0646\u0629 \u0645\u0633\u062a\u0647\u062f\u0641\u0629 \u0645\u0633\u062a\u0642\u0628\u0644\u064a\u0629)",
    "\u00e0 v\u00e9rifier (ann\u00e9e cible atteinte)" = "\u0644\u0644\u062a\u062d\u0642\u0642 (\u0628\u0644\u0648\u063a \u0627\u0644\u0633\u0646\u0629 \u0627\u0644\u0645\u0633\u062a\u0647\u062f\u0641\u0629)",
    "1 Target in the future: to verify later" = "1 \u0647\u062f\u0641 \u0645\u0633\u062a\u0642\u0628\u0644\u064a: \u0644\u0644\u062a\u062d\u0642\u0642 \u0644\u0627\u062d\u0642\u064b\u0627",
    "2 Target year reached: verify now" = "2 \u0628\u0644\u0648\u063a \u0627\u0644\u0633\u0646\u0629 \u0627\u0644\u0645\u0633\u062a\u0647\u062f\u0641\u0629: \u062a\u062d\u0642\u0642 \u0627\u0644\u0622\u0646",
    "3 No target year: not time-bound" = "3 \u0628\u0644\u0627 \u0633\u0646\u0629 \u0645\u0633\u062a\u0647\u062f\u0641\u0629: \u063a\u064a\u0631 \u0645\u0631\u062a\u0628\u0637 \u0628\u0632\u0645\u0646",
    "Led from Africa (first or last author)" = "\u0628\u0642\u064a\u0627\u062f\u0629 \u0623\u0641\u0631\u064a\u0642\u064a\u0629 (\u0627\u0644\u0645\u0624\u0644\u0641 \u0627\u0644\u0623\u0648\u0644 \u0623\u0648 \u0627\u0644\u0623\u062e\u064a\u0631)",
    "African co-author only" = "\u0645\u0624\u0644\u0641 \u0645\u0634\u0627\u0631\u0643 \u0623\u0641\u0631\u064a\u0642\u064a \u0641\u0642\u0637",
    "No African affiliation" = "\u0628\u0644\u0627 \u0627\u0646\u062a\u0645\u0627\u0621 \u0623\u0641\u0631\u064a\u0642\u064a",
    "Unknown" = "\u063a\u064a\u0631 \u0645\u0639\u0631\u0648\u0641",
    "isol\u00e9" = "\u0645\u0639\u0632\u0648\u0644",
    "couverture partielle" = "\u062a\u063a\u0637\u064a\u0629 \u062c\u0632\u0626\u064a\u0629",
    "couverture solide" = "\u062a\u063a\u0637\u064a\u0629 \u0642\u0648\u064a\u0629",
    "1 \u00e9tude" = "\u062f\u0631\u0627\u0633\u0629 \u0648\u0627\u062d\u062f\u0629",
    "confirmee" = "\u0645\u0624\u0643\u062f",
    "partiellement confirmee" = "\u0645\u0624\u0643\u062f \u062c\u0632\u0626\u064a\u064b\u0627",
    "infirmee" = "\u0645\u062f\u062d\u0648\u0636",
    "Enregistrements identifi\u00e9s (Europe PMC, PubMed, 2015 \u00e0 aujourd'hui, sans pr\u00e9prints)" = "\u0627\u0644\u0633\u062c\u0644\u0627\u062a \u0627\u0644\u0645\u062d\u062f\u062f\u0629 (Europe PMC \u0648PubMed\u060c \u0645\u0646 2015 \u062d\u062a\u0649 \u0627\u0644\u064a\u0648\u0645\u060c \u062f\u0648\u0646 \u0637\u0628\u0639\u0627\u062a \u0623\u0648\u0644\u064a\u0629)",
    "Doublons retir\u00e9s" = "\u0627\u0644\u062a\u0643\u0631\u0627\u0631\u0627\u062a \u0627\u0644\u0645\u062d\u0630\u0648\u0641\u0629",
    "Enregistrements examin\u00e9s" = "\u0627\u0644\u0633\u062c\u0644\u0627\u062a \u0627\u0644\u0645\u0641\u062d\u0648\u0635\u0629",
    "E2 retract\u00e9e" = "E2 \u0645\u0633\u062d\u0648\u0628\u0629",
    "E7 revue ou revue syst\u00e9matique (\u00e0 part, tier T1)" = "E7 \u0645\u0631\u0627\u062c\u0639\u0629 \u0623\u0648 \u0645\u0631\u0627\u062c\u0639\u0629 \u0645\u0646\u0647\u062c\u064a\u0629 (\u0639\u0644\u0649 \u062d\u062f\u0629\u060c \u0627\u0644\u0645\u0633\u062a\u0648\u0649 T1)",
    "E6 commentaire, \u00e9ditorial, lettre, actualit\u00e9" = "E6 \u062a\u0639\u0644\u064a\u0642 \u0623\u0648 \u0627\u0641\u062a\u062a\u0627\u062d\u064a\u0629 \u0623\u0648 \u0631\u0633\u0627\u0644\u0629 \u0623\u0648 \u062e\u0628\u0631",
    "E9 r\u00e9sum\u00e9 absent ou inexploitable" = "E9 \u0627\u0644\u0645\u0644\u062e\u0635 \u063a\u0627\u0626\u0628 \u0623\u0648 \u063a\u064a\u0631 \u0635\u0627\u0644\u062d",
    "E4 sans cadre africain" = "E4 \u0628\u0644\u0627 \u0633\u064a\u0627\u0642 \u0623\u0641\u0631\u064a\u0642\u064a",
    "E3 maladie non infectieuse" = "E3 \u0645\u0631\u0636 \u063a\u064a\u0631 \u0645\u0639\u062f\u064d",
    "E5 pas de mod\u00e8le pr\u00e9dictif d\u00e9tect\u00e9" = "E5 \u0644\u0645 \u064a\u064f\u0643\u062a\u0634\u0641 \u0646\u0645\u0648\u0630\u062c \u062a\u0646\u0628\u0624\u064a",
    "Domaine ou mod\u00e8le \u00e0 confirmer par un humain (file de revue)" = "\u0645\u062c\u0627\u0644 \u0623\u0648 \u0646\u0645\u0648\u0630\u062c \u064a\u062d\u062a\u0627\u062c \u062a\u0623\u0643\u064a\u062f\u064b\u0627 \u0628\u0634\u0631\u064a\u064b\u0627 (\u0642\u0627\u0626\u0645\u0629 \u0627\u0644\u0645\u0631\u0627\u062c\u0639\u0629)",
    "\u00c9tudes incluses (r\u00e8gles, non valid\u00e9 humain)" = "\u0627\u0644\u062f\u0631\u0627\u0633\u0627\u062a \u0627\u0644\u0645\u0634\u0645\u0648\u0644\u0629 (\u0642\u0648\u0627\u0639\u062f\u060c \u062f\u0648\u0646 \u062a\u062d\u0642\u0642 \u0628\u0634\u0631\u064a)",
    "All" = "\u0627\u0644\u0643\u0644",
    "Studies" = "\u062f\u0631\u0627\u0633\u0627\u062a",
    "Studies with an author affiliated here: " = "\u062f\u0631\u0627\u0633\u0627\u062a \u0644\u0647\u0627 \u0645\u0624\u0644\u0641 \u0645\u0646\u062a\u0633\u0628 \u0647\u0646\u0627: ",
    "RCC" = "RCC",
    "Unspecified" = "\u063a\u064a\u0631 \u0645\u062d\u062f\u062f",
    "Northern" = "\u0627\u0644\u0634\u0645\u0627\u0644",
    "Western" = "\u0627\u0644\u063a\u0631\u0628",
    "Central" = "\u0627\u0644\u0648\u0633\u0637",
    "Eastern" = "\u0627\u0644\u0634\u0631\u0642",
    "Southern" = "\u0627\u0644\u062c\u0646\u0648\u0628",
    "high" = "\u0623\u0648\u0644\u0648\u064a\u0629 \u0639\u0627\u0644\u064a\u0629",
    "medium" = "\u0623\u0648\u0644\u0648\u064a\u0629 \u0645\u062a\u0648\u0633\u0637\u0629",
    "low" = "\u0623\u0648\u0644\u0648\u064a\u0629 \u0645\u0646\u062e\u0641\u0636\u0629",
    "immediate" = "\u0641\u0648\u0631\u064a",
    "weekly" = "\u0623\u0633\u0628\u0648\u0639\u064a",
    "monthly" = "\u0634\u0647\u0631\u064a",
    "africa_cdc" = "\u0645\u0631\u0627\u0643\u0632 \u0623\u0641\u0631\u064a\u0642\u064a\u0627 \u0644\u0645\u0643\u0627\u0641\u062d\u0629 \u0627\u0644\u0623\u0645\u0631\u0627\u0636",
    "moh" = "\u0648\u0632\u0627\u0631\u0627\u062a \u0627\u0644\u0635\u062d\u0629",
    "rcc" = "\u0645\u0631\u0627\u0643\u0632 \u0627\u0644\u062a\u0639\u0627\u0648\u0646 \u0627\u0644\u0625\u0642\u0644\u064a\u0645\u064a\u0629 (RCC)",
    "partner" = "\u0627\u0644\u0634\u0631\u0643\u0627\u0621",
    "analyst" = "\u0627\u0644\u0645\u062d\u0644\u0644\u0648\u0646"),
  sw = c("VIH/sida" = "VVU/UKIMWI",
    "Paludisme" = "Malaria",
    "COVID-19" = "UVIKO-19",
    "Non pr\u00e9cis\u00e9 (infectieux g\u00e9n\u00e9rique)" = "Haijabainishwa (maambukizi ya jumla)",
    "Tuberculose" = "Kifua kikuu",
    "Ebola / filovirus" = "Ebola / filovirus",
    "H\u00e9patites" = "Homa ya ini",
    "Fi\u00e8vre de la vall\u00e9e du Rift" = "Homa ya Bonde la Ufa",
    "Schistosomiase" = "Kichocho",
    "Grippe" = "Mafua (influenza)",
    "Chol\u00e9ra" = "Kipindupindu",
    "Mpox" = "Mpox",
    "Trypanosomiase" = "Ugonjwa wa kusinzia (trypanosomiasis)",
    "Lassa" = "Homa ya Lassa",
    "Typho\u00efde" = "Homa ya matumbo (typhoid)",
    "Helminthiases" = "Minyoo (helminthiasis)",
    "M\u00e9ningite" = "Homa ya uti wa mgongo (meningitis)",
    "Dengue" = "Dengue",
    "Rougeole" = "Surua",
    "Polio" = "Polio",
    "Leishmaniose" = "Leishmaniasis",
    "Rage" = "Kichaa cha mbwa",
    "Fi\u00e8vre jaune" = "Homa ya manjano",
    "Chikungunya" = "Chikungunya",
    "Zika" = "Zika",
    "R\u00e9sistance antimicrobienne" = "Usugu wa vimelea dhidi ya dawa",
    "Peste" = "Tauni",
    "HPV" = "HPV",
    "Fi\u00e8vre CCHF" = "Homa ya Crimea-Kongo (CCHF)",
    "VRS" = "RSV",
    "Infections respiratoires" = "Maambukizi ya njia ya hewa",
    "Filariose lymphatique" = "Matende na busha (filariasis)",
    "Coqueluche" = "Kifaduro",
    "Onchocercose" = "Onchocerciasis (upofu wa mto)",
    "Anthrax" = "Kimeta (anthrax)",
    "Dipht\u00e9rie" = "Dondakoo (diphtheria)",
    "Trachome" = "Trakoma",
    "Compartimental / m\u00e9caniste" = "Vyumba / kimekanika",
    "S\u00e9ries temporelles / pr\u00e9vision" = "Mfululizo wa muda / utabiri",
    "Apprentissage automatique / IA" = "Kujifunza kwa mashine / AI",
    "Simulation / sc\u00e9narios" = "Uigaji / hali dhahania",
    "Agent / individu-centr\u00e9" = "Msingi wa wakala / mtu mmoja mmoja",
    "\u00c9conomique / d\u00e9cisionnel" = "Kiuchumi / uamuzi",
    "R\u00e9gression / pr\u00e9diction statistique" = "Rejeshi / utabiri wa kitakwimu",
    "Phylodynamique / g\u00e9nomique" = "Filodainamiki / jenomiki",
    "Spatial / cartographie du risque" = "Anga / ramani ya hatari",
    "Projection de charge / tendances" = "Makadirio ya mzigo / mielekeo",
    "national" = "Kitaifa",
    "r\u00e9gional/continental" = "Kikanda/bara",
    "multi-pays" = "Nchi nyingi",
    "mondial" = "Ulimwenguni",
    "non applicable" = "Haihusiki",
    "en attente (ann\u00e9e cible future)" = "Inasubiri (mwaka lengwa wa baadaye)",
    "\u00e0 v\u00e9rifier (ann\u00e9e cible atteinte)" = "Ya kuthibitishwa (mwaka lengwa umefika)",
    "1 Target in the future: to verify later" = "1 Lengo la baadaye: kuthibitishwa baadaye",
    "2 Target year reached: verify now" = "2 Mwaka lengwa umefika: thibitisha sasa",
    "3 No target year: not time-bound" = "3 Hakuna mwaka lengwa: haina muda",
    "Led from Africa (first or last author)" = "Zinazoongozwa kutoka Afrika (mwandishi wa kwanza au wa mwisho)",
    "African co-author only" = "Mwandishi mwenza wa Afrika pekee",
    "No African affiliation" = "Hakuna uhusiano wa Afrika",
    "Unknown" = "Haijulikani",
    "isol\u00e9" = "Pekee",
    "couverture partielle" = "Ufunikaji wa sehemu",
    "couverture solide" = "Ufunikaji imara",
    "1 \u00e9tude" = "Utafiti 1",
    "confirmee" = "Imethibitishwa",
    "partiellement confirmee" = "Imethibitishwa kwa sehemu",
    "infirmee" = "Imekanushwa",
    "Enregistrements identifi\u00e9s (Europe PMC, PubMed, 2015 \u00e0 aujourd'hui, sans pr\u00e9prints)" = "Rekodi zilizotambuliwa (Europe PMC, PubMed, 2015 hadi leo, bila machapisho ya awali)",
    "Doublons retir\u00e9s" = "Marudio yaliyoondolewa",
    "Enregistrements examin\u00e9s" = "Rekodi zilizochunguzwa",
    "E2 retract\u00e9e" = "E2 imeondolewa rasmi",
    "E7 revue ou revue syst\u00e9matique (\u00e0 part, tier T1)" = "E7 mapitio au mapitio ya kimfumo (kando, kiwango T1)",
    "E6 commentaire, \u00e9ditorial, lettre, actualit\u00e9" = "E6 maoni, tahariri, barua, habari",
    "E9 r\u00e9sum\u00e9 absent ou inexploitable" = "E9 muhtasari haupo au haufai",
    "E4 sans cadre africain" = "E4 hakuna muktadha wa Afrika",
    "E3 maladie non infectieuse" = "E3 ugonjwa usioambukiza",
    "E5 pas de mod\u00e8le pr\u00e9dictif d\u00e9tect\u00e9" = "E5 hakuna modeli ya utabiri iliyogunduliwa",
    "Domaine ou mod\u00e8le \u00e0 confirmer par un humain (file de revue)" = "Eneo au modeli ya kuthibitishwa na binadamu (foleni ya mapitio)",
    "\u00c9tudes incluses (r\u00e8gles, non valid\u00e9 humain)" = "Tafiti zilizojumuishwa (kanuni, bila uthibitisho wa binadamu)",
    "All" = "Zote",
    "Studies" = "Tafiti",
    "Studies with an author affiliated here: " = "Tafiti zenye mwandishi anayehusishwa hapa: ",
    "RCC" = "RCC",
    "Unspecified" = "Haijabainishwa",
    "Northern" = "Kaskazini",
    "Western" = "Magharibi",
    "Central" = "Kati",
    "Eastern" = "Mashariki",
    "Southern" = "Kusini",
    "high" = "Kipaumbele cha juu",
    "medium" = "Kipaumbele cha kati",
    "low" = "Kipaumbele cha chini",
    "immediate" = "Mara moja",
    "weekly" = "Kila wiki",
    "monthly" = "Kila mwezi",
    "africa_cdc" = "Africa CDC",
    "moh" = "Wizara za Afya",
    "rcc" = "Vituo vya Ushirikiano vya Kanda (RCC)",
    "partner" = "Washirika",
    "analyst" = "Wachambuzi")
)
SIGT <- list(
  en = c("aucun crit\u00e8re de transparence" = "no transparency criterion", "\u00e9pid\u00e9mie active/surveill\u00e9e" = "active/monitored outbreak", "dirig\u00e9 depuis l'Afrique" = "led from Africa", "mondial incl. Afrique" = "global incl. Africa", "pathog\u00e8ne prioritaire" = "priority pathogen", "sortie pr\u00e9dictive" = "predictive output", "centr\u00e9 Afrique" = "Africa-centred", "horizon proche" = "near horizon", "preuve" = "evidence", "\u226490 j" = "\u226490 d", "\u226430 j" = "\u226430 d"),
  fr = NULL,
  pt = c("aucun crit\u00e8re de transparence" = "nenhum crit\u00e9rio de transpar\u00eancia", "\u00e9pid\u00e9mie active/surveill\u00e9e" = "surto ativo/vigiado", "dirig\u00e9 depuis l'Afrique" = "liderado a partir de \u00c1frica", "mondial incl. Afrique" = "mundial incl. \u00c1frica", "pathog\u00e8ne prioritaire" = "agente patog\u00e9nico priorit\u00e1rio", "sortie pr\u00e9dictive" = "resultado preditivo", "centr\u00e9 Afrique" = "centrado em \u00c1frica", "horizon proche" = "horizonte pr\u00f3ximo", "preuve" = "evid\u00eancia", "\u226490 j" = "\u226490 d", "\u226430 j" = "\u226430 d"),
  es = c("aucun crit\u00e8re de transparence" = "ning\u00fan criterio de transparencia", "\u00e9pid\u00e9mie active/surveill\u00e9e" = "brote activo/vigilado", "dirig\u00e9 depuis l'Afrique" = "liderado desde \u00c1frica", "mondial incl. Afrique" = "mundial incl. \u00c1frica", "pathog\u00e8ne prioritaire" = "pat\u00f3geno prioritario", "sortie pr\u00e9dictive" = "resultado predictivo", "centr\u00e9 Afrique" = "centrado en \u00c1frica", "horizon proche" = "horizonte cercano", "preuve" = "evidencia", "\u226490 j" = "\u226490 d", "\u226430 j" = "\u226430 d"),
  ar = c("aucun crit\u00e8re de transparence" = "\u0644\u0627 \u0645\u0639\u064a\u0627\u0631 \u0634\u0641\u0627\u0641\u064a\u0629", "\u00e9pid\u00e9mie active/surveill\u00e9e" = "\u0641\u0627\u0634\u064a\u0629 \u0646\u0634\u0637\u0629/\u0645\u0631\u0635\u0648\u062f\u0629", "dirig\u00e9 depuis l'Afrique" = "\u0628\u0642\u064a\u0627\u062f\u0629 \u0623\u0641\u0631\u064a\u0642\u064a\u0629", "mondial incl. Afrique" = "\u0639\u0627\u0644\u0645\u064a \u0628\u0645\u0627 \u0641\u064a\u0647 \u0623\u0641\u0631\u064a\u0642\u064a\u0627", "pathog\u00e8ne prioritaire" = "\u0645\u0633\u0628\u0628 \u0645\u0631\u0636\u064a \u0630\u0648 \u0623\u0648\u0644\u0648\u064a\u0629", "sortie pr\u00e9dictive" = "\u0645\u062e\u0631\u062c\u0627\u062a \u062a\u0646\u0628\u0624\u064a\u0629", "centr\u00e9 Afrique" = "\u0645\u062d\u0648\u0631\u0647 \u0623\u0641\u0631\u064a\u0642\u064a\u0627", "horizon proche" = "\u0623\u0641\u0642 \u0642\u0631\u064a\u0628", "preuve" = "\u0623\u062f\u0644\u0629", "\u226490 j" = "\u226490 \u064a\u0648\u0645\u064b\u0627", "\u226430 j" = "\u226430 \u064a\u0648\u0645\u064b\u0627"),
  sw = c("aucun crit\u00e8re de transparence" = "hakuna kigezo cha uwazi", "\u00e9pid\u00e9mie active/surveill\u00e9e" = "mlipuko unaoendelea/unaofuatiliwa", "dirig\u00e9 depuis l'Afrique" = "unaoongozwa kutoka Afrika", "mondial incl. Afrique" = "ulimwengu pamoja na Afrika", "pathog\u00e8ne prioritaire" = "kimelea cha kipaumbele", "sortie pr\u00e9dictive" = "matokeo ya utabiri", "centr\u00e9 Afrique" = "unaolenga Afrika", "horizon proche" = "upeo wa karibu", "preuve" = "ushahidi", "\u226490 j" = "\u2264siku 90", "\u226430 j" = "\u2264siku 30")
)
## <<< LABELS

expl <- function(d) {
  if (!nrow(d)) return(data.frame(id = integer(), country1 = character()))
  d %>% mutate(country1 = strsplit(countries_name, ";")) %>% unnest(country1) %>% mutate(country1 = trimws(country1)) %>% filter(country1 != "")
}
th <- theme_minimal(base_size = 13)
year_default <- c(max(min(reg$year, na.rm = TRUE), 2015L), max(reg$year, na.rm = TRUE))
preis_css <- "
.skin-blue .main-header .logo{height:64px!important;line-height:64px!important;background:#0F2E1B!important;font-weight:800;font-size:17px;letter-spacing:.2px;}
.skin-blue .main-header .logo:hover{background:#0F2E1B!important;}
.skin-blue .main-header .navbar{min-height:64px!important;background:linear-gradient(90deg,#1A5632 0%,#14442A 55%,#0F2E1B 100%)!important;border-bottom:3px solid #F0B323;}
.skin-blue .main-header .navbar .sidebar-toggle{height:64px;line-height:34px;}
.skin-blue .main-sidebar{padding-top:64px!important;background:#0F2E1B!important;}
.skin-blue .sidebar-menu>li>a{color:#E3EDE6;padding:9px 15px;font-size:13.5px;}
.skin-blue .sidebar-menu>li.active>a,.skin-blue .sidebar-menu>li:hover>a{background:#1A5632!important;color:#FFFFFF;border-left-color:#F0B323!important;}
.content-wrapper,.right-side{background:#F3F6F4!important;}
.skin-blue .main-header .navbar .preis-permanent-title{position:absolute!important;top:0;left:50%;float:none!important;transform:translateX(-50%);width:calc(100% - 150px);max-width:1000px;height:64px;margin:0;padding:0 10px;pointer-events:none;}
.preis-title-wrap{height:64px;display:flex;flex-direction:column;align-items:center;justify-content:center;text-align:center;line-height:1.15;}
.preis-main-title{color:#FFFFFF;font-size:19px;font-weight:800;white-space:nowrap;}
.preis-subtitle{color:#E8F0EA;font-size:12.5px;margin-top:5px;white-space:nowrap;}
.preis-pill{display:inline-block;margin-left:10px;padding:1px 8px;border-radius:3px;background:#FFF3CD;color:#664D03;font-weight:700;font-size:11.5px;}
.preis-upd{display:inline-block;margin-left:8px;padding:1px 8px;border-radius:3px;background:#F0B323;color:#0F2E1B;font-weight:700;font-size:11.5px;}
@media (max-width:1280px){.preis-main-title{font-size:16px;}.preis-subtitle{font-size:11px;}}
@media (max-width:1000px){.preis-subtitle{display:none;}.preis-main-title{font-size:13px;white-space:normal;}}
.no-tr .shiny-options-group{margin-left:0!important;}
.no-tr .radio-inline{margin:2px 4px 2px 0!important;padding:3px 10px!important;border:1px solid #3B7A56;border-radius:14px;font-size:12px;line-height:1.3;color:#E3EDE6!important;cursor:pointer;position:relative;}
@supports selector(:has(*)){.no-tr .radio-inline input[type=radio]{position:absolute;opacity:0;pointer-events:none;margin:0!important;}.no-tr .radio-inline:has(input:checked){background:#F0B323;border-color:#F0B323;color:#0F2E1B!important;font-weight:700;}}
.box{border-radius:6px;box-shadow:0 1px 3px rgba(15,46,27,.12);}
.box.box-solid>.box-header .box-title{font-weight:700;font-size:15px;}
.small-box{border-radius:8px;}
.small-box h3{font-weight:800;}
#map_af{min-height:620px;border-radius:10px;border:1px solid #cfd8d3;}
.leaflet-container{font-family:inherit;background:#DCE8EE;}
"

ui <- dashboardPage(title = "PREIS-Modeling", skin = "blue",
  dashboardHeader(
    title = tags$span(class = "no-tr", "PREIS-Modeling"),
    tags$li(class = "dropdown preis-permanent-title",
      tags$div(class = "preis-title-wrap",
        tags$div(class = "no-tr preis-main-title", "Pan-African Real-time Epidemiological Intelligence System"),
        tags$div(class = "preis-subtitle",
          tags$span("Predictive modelling studies in Africa"),
          tags$span(class = "preis-pill", "Research prototype, not validated by humans"),
          tags$span(class = "preis-upd", tags$span("Last updated"), tags$span(class = "no-tr", paste0(": ", upd_txt))))))),
  dashboardSidebar(
    sidebarMenu(
      menuItem("Overview", tabName = "ov", icon = icon("chart-line")),
      menuItem("Inventory", tabName = "inv", icon = icon("table")),
      menuItem("Africa map", tabName = "map", icon = icon("earth-africa")),
      menuItem("Predictions and evidence", tabName = "pred", icon = icon("bullseye")),
      menuItem("Convergence", tabName = "conv", icon = icon("layer-group")),
      menuItem("Africa focus", tabName = "afr", icon = icon("globe-africa")),
      menuItem("Modellers", tabName = "mod", icon = icon("users")),
      menuItem("Alerts by audience", tabName = "alr", icon = icon("bell")),
      menuItem("Search protocol (PRISMA)", tabName = "prot", icon = icon("filter")),
      menuItem("Historical validation", tabName = "bt", icon = icon("scale-balanced")),
      menuItem("Downloads", tabName = "dl", icon = icon("download")),
      menuItem("Methods and limits", tabName = "lim", icon = icon("circle-info"))),
    br(),
    tags$style(HTML(".main-header .logo,.main-header .navbar{background:#1A5632!important;} .main-header .logo:hover{background:#14442A!important;} .main-header .navbar .sidebar-toggle:hover{background:#14442A!important;} .skin-blue .sidebar-menu>li.active>a,.skin-blue .sidebar-menu>li:hover>a{border-left-color:#F0B323!important;} .box.box-primary{border-top-color:#1A5632!important;} .bg-green,.small-box.bg-green{background-color:#1A5632!important;} .bg-yellow,.small-box.bg-yellow{background-color:#F0B323!important;color:#0F2E1B!important;} .box.box-solid.box-primary>.box-header,.box.box-solid.box-success>.box-header{background:#1A5632!important;} .box.box-solid.box-info>.box-header{background:#0F2E1B!important;} .box.box-solid.box-warning>.box-header{background:#F0B323!important;color:#0F2E1B!important;} .content-wrapper a:not(.btn){color:#1A5632;} .btn-default{border-color:#1A5632;color:#1A5632;} .skin-blue .sidebar-menu>li.active>a{background:#0F2E1B!important;}  .nav-tabs-custom>.nav-tabs>li.active{border-top-color:#1A5632!important;} .no-tr label{color:#ddd;font-weight:600;} .no-tr .shiny-options-group{margin-left:10px;} #lang-draft{padding:0 2px 6px 2px;font-size:11px;color:#f0ad4e;} html[lang='ar'] .content-wrapper{direction:rtl;} #map_af{border-radius:8px;border:1px solid #cfd8d3;}")),
    tags$div(class = "no-tr", style = "padding:0 10px;",
      radioButtons("ui_lang", label = NULL, selected = "en", inline = TRUE, choices = c("English" = "en", "Fran\u00e7ais" = "fr", "Portugu\u00eas" = "pt", "Espa\u00f1ol" = "es", "\u0627\u0644\u0639\u0631\u0628\u064a\u0629" = "ar", "Kiswahili" = "sw")),
      tags$div(id = "lang-draft")),
    tags$div(style = "padding:0 10px;font-size:11px;color:#aaa;text-transform:uppercase;letter-spacing:1px;margin-bottom:6px;", "Filters"),
    sliderInput("f_year", "Year", min = min(reg$year, na.rm = TRUE), max = max(reg$year, na.rm = TRUE), value = year_default, sep = ""),
    selectInput("f_path", "Disease", cho(reg$pathogen_v2), "All"),
    selectInput("f_tier", "Evidence level", cho(reg$evidence_tier), "All"),
    selectInput("f_rcc", "RCC", cho(ref$rcc), "All"),
    selectInput("f_ctry", "Country", cho(ref$country), "All"),
    selectInput("f_scope", "Geographic scope", cho(reg$geo_scope_v2), "All"),
    checkboxInput("f_cand", "Include candidates to review", FALSE),
    div(style = "padding:6px 15px 14px;", actionButton("reset_filters", "Reset filters", icon = icon("rotate-left"), width = "100%"))),
  dashboardBody(
    tags$head(tags$script(src = "i18n.js"), tags$script(src = "audio_tour.js"), tags$style(HTML(preis_css))),
    tags$div(style = "display:none", textOutput("at_stats")),
    tabItems(
      tabItem("ov",
        fluidRow(valueBoxOutput("k1", 3), valueBoxOutput("k2", 3), valueBoxOutput("k3", 3), valueBoxOutput("k4", 3)),
        fluidRow(box(width = 6, status = "success", solidHeader = TRUE, title = "Studies by disease", plotOutput("p_path", height = 380)),
                 box(width = 6, status = "primary", solidHeader = TRUE, title = "Evidence level (T0-T4)", plotOutput("p_tier", height = 380))),
        fluidRow(box(width = 6, status = "warning", solidHeader = TRUE, title = "Studies by year", plotOutput("p_year", height = 330)),
                 box(width = 6, status = "warning", solidHeader = TRUE, title = "Studies by model type", plotOutput("p_class", height = 330))),
        tags$p(style = "color:#555", CAV)),
      tabItem("inv", fluidRow(box(width = 12, status = "primary", solidHeader = TRUE, title = "Inventory of retained studies", DTOutput("t_inv"))), tags$p(style = "color:#555", NOTE_DATA)),
      tabItem("map",
        fluidRow(box(width = 12, status = "danger", solidHeader = TRUE, title = "Number of studies per country (African countries)",
          checkboxInput("show_names", "Show country names", FALSE), leafletOutput("map_af", height = "calc(100vh - 170px)"))),
        fluidRow(box(width = 6, status = "danger", solidHeader = TRUE, title = "Studies by RCC", plotOutput("p_rcc", height = 320)),
                 box(width = 6, status = "danger", solidHeader = TRUE, title = "Top countries", plotOutput("p_ctry", height = 320)))),
      tabItem("pred",
        fluidRow(box(width = 7, status = "primary", solidHeader = TRUE, title = "Evidence and verification map", plotOutput("p_evmap", height = 560)),
                 box(width = 5, status = "info", solidHeader = TRUE, title = "Evidence tiers", plotOutput("p_evtier", height = 300),
                     tags$ul(style = "font-size:12px", tags$li("T4: external or prospective validation, or multi-model"), tags$li("T3: internal validation or calibration"), tags$li("T2: model without described validation"), tags$li("T1: review, commentary or framework"), tags$li("T0: outside modelling")),
                     tags$p(style = "font-size:11px;color:#555", "Evidence is read from the abstract only (provisional)."))),
        fluidRow(box(width = 12, status = "info", solidHeader = TRUE, title = "Model type by disease (bubble size = studies, colour = share with evidence T3 or higher)", plotOutput("p_evbub", height = 460))),
        fluidRow(box(width = 12, status = "primary", solidHeader = TRUE, title = "What, where, when, with what evidence",
          tags$p("Predicted values (point, interval) are not yet extracted from the articles: only the study, place, year and evidence level are available."), DTOutput("t_pred"))),
        fluidRow(box(width = 6, status = "warning", solidHeader = TRUE, title = "Realization status of the studies", plotOutput("p_real", height = 300)),
                 box(width = 6, status = "warning", solidHeader = TRUE, title = "Target year", plotOutput("p_target", height = 300)))),
      tabItem("conv",
        fluidRow(box(width = 12, status = "info", solidHeader = TRUE, title = "Study coverage by disease and country", plotOutput("p_heat", height = 460))),
        fluidRow(box(width = 12, status = "primary", solidHeader = TRUE, title = "Coverage state", DTOutput("t_cov"))),
        tags$p(style = "color:#555", "Independent groups and divergence of values cannot yet be assessed: they require authors and predicted values (after the first real Europe PMC fetch).")),
      tabItem("afr",
        fluidRow(valueBoxOutput("a1", 4), valueBoxOutput("a2", 4), valueBoxOutput("a3", 4)),
        fluidRow(box(width = 6, status = "danger", solidHeader = TRUE, title = "Geographic scope of retained studies", plotOutput("p_scope", height = 340)),
                 box(width = 6, status = "danger", solidHeader = TRUE, title = "Who leads the modelling studies on Africa", plotOutput("p_led", height = 340))),
        fluidRow(box(width = 12, status = "warning", solidHeader = TRUE, title = "Leadership by year", plotOutput("p_led_year", height = 300))),
        tags$p(style = "color:#555", "Leadership is read from author affiliations in PubMed (first or last author with an African affiliation); it is descriptive and does not measure the quality of partnerships.")),
      tabItem("mod", fluidRow(box(width = 12, status = "warning", solidHeader = TRUE, title = "Map of modellers",
        tags$p("Countries of African affiliation of the authors of the retained studies (aggregated by country; no named researcher is shown pending a decision on visibility)."),
        leafletOutput("map_mod", height = 480)))),
      tabItem("alr",
        fluidRow(box(width = 12, status = "danger", solidHeader = TRUE, title = "Alerts by audience",
          fluidRow(column(3, selectInput("a_aud", "Audience", c("africa_cdc", "moh", "rcc", "partner", "analyst"), "africa_cdc")),
                   column(3, checkboxGroupInput("a_tier", "Alert tier", c("immediate", "weekly", "monthly"), c("immediate", "weekly", "monthly"), inline = TRUE)),
                   column(3, selectInput("a_lvl", "Minimum priority", c("low", "medium", "high"), "medium")),
                   column(3, selectInput("a_rcc", "RCC", cho(ref$rcc), "All"))),
          fluidRow(column(4, selectInput("a_ctry", "Country", cho(ref$country), "All")), column(4, selectInput("a_path", "Disease", cho(alerts$pathogen), "All"))))),
        fluidRow(box(width = 7, status = "primary", solidHeader = TRUE, title = "Alerts matching these criteria", DTOutput("t_alr")),
                 box(width = 5, status = "warning", solidHeader = TRUE, title = "Preview of the email this audience would receive", uiOutput("mail_prev")))),
      tabItem("prot",
        fluidRow(box(width = 6, status = "primary", solidHeader = TRUE, title = "PRISMA flow (recomputed at each run)", DTOutput("t_prisma")),
                 box(width = 6, status = "info", solidHeader = TRUE, title = "Eligibility criteria",
                     tags$b("Inclusion"), tags$ul(style = "font-size:12px", tags$li("I1: peer-reviewed final publication (PubMed), 2015 to date; preprints excluded"), tags$li("I2: human infectious disease (incl. zoonoses)"), tags$li("I3: African setting (global studies kept in a separate stratum)"), tags$li("I4: quantitative model giving a prediction, projection, forecast, scenario or risk map"), tags$li("I5: abstract in English, French or Portuguese")),
                     tags$b("Exclusion"), tags$ul(style = "font-size:12px", tags$li("E2 retracted; E3 non-infectious; E4 no African setting; E5 no predictive model"), tags$li("E6 commentary, editorial, letter; E7 review (kept apart); E8 duplicate; E9 abstract missing")))),
        tags$p(style = "color:#555", "Single database (Europe PMC / PubMed). Embase, Scopus, Web of Science, reference chasing and grey literature (WHO, Africa CDC, ECDC, hubs) remain to be done. Screening is by explicit rules and AI reviewers; no human validation yet.")),
      tabItem("bt",
        fluidRow(valueBoxOutput("b1", 4), valueBoxOutput("b2", 4), valueBoxOutput("b3", 4)),
        fluidRow(box(width = 12, status = "primary", solidHeader = TRUE, title = "Observed / predicted, Ebola West Africa 2014-15 (1 = exact; below 1 = overestimate)", plotOutput("p_bt", height = 380))),
        fluidRow(box(width = 12, status = "info", solidHeader = TRUE, title = "Details of the 22 forecasts", DTOutput("t_bt"))),
        tags$p("Part 7a - historical test (done once). Part 7b - continuous follow-up of new predictions against observations (starts after the first real fetch)."),
        tags$p(style = "color:#555", "Source: Chretien, Riley, George, eLife 2015;4:e09186, supplementary file 4 (WHO observed). Test case on published forecasts, not an indicator of current reliability.")),
      tabItem("dl", fluidRow(
        box(width = 4, status = "success", solidHeader = TRUE, title = "Filtered studies", downloadButton("dl_reg", "Download CSV")),
        box(width = 4, status = "danger", solidHeader = TRUE, title = "Alerts (current criteria)", downloadButton("dl_alr", "Download CSV")),
        box(width = 4, status = "info", solidHeader = TRUE, title = "Historical validation table", downloadButton("dl_bt", "Download CSV")))),
      tabItem("lim", fluidRow(box(width = 12, status = "warning", solidHeader = TRUE, title = "Methods and limits",
        tags$p(tags$b("Status: research prototype.")), tags$ul(
          tags$li(CAV),
          tags$li("Precision of retained studies about 0.67 and recall about 0.49: provisional estimates, AI labels, to be confirmed by a human panel."),
          tags$li("Historical validation: methods inspired by Funk et al. 2019 and Bracher et al. 2021; verdict thresholds not validated; the 22 forecasts come from a published review (possible selection)."),
          tags$li("Data source: the current 151 retained studies come from an existing corpus (V10 snapshot, 4,998 articles, mostly 2025-2026, collected up to 4 May 2026) filtered by rules. A new full search from 2015 with preprints (Europe PMC) has not been run yet and will widen coverage."),
          tags$li(NOTE_DATA)),
        tags$p(tags$span("Last data load"), tags$span(paste0(": ", data_stamp))))))
    )))

server <- function(input, output, session) {
  # ---- langue des DONNEES (maladies, classes, statuts, graphiques) : cote serveur, car les graphiques sont des images
  lang <- reactive({ l <- input$ui_lang; if (is.null(l) || !l %in% LANGS) "en" else l })
  tv <- function(x, l = lang()) { m <- TRX[[l]]; x <- as.character(x); o <- unname(m[x]); ifelse(is.na(o) | is.na(x), x, o) }
  # graphiques (images) : l'arabe exige une police avec mise en forme des lettres absente du serveur -> libelles anglais dans les images, arabe dans tableaux et menus
  tvp <- function(x) tv(x, if (lang() == "ar") "en" else lang())
  trs <- function(x) { m <- SIGT[[lang()]]; if (is.null(m)) return(x); for (k in names(m)) x <- gsub(k, m[[k]], x, fixed = TRUE); x }
  lcol <- function() setNames(LCOL, tvp(names(LCOL)))
  rcol <- function() setNames(rcc_colors, tvp(names(rcc_colors)))
  vcol <- function() setNames(VCOL, tvp(names(VCOL)))
  observeEvent(lang(), {   # libelles des menus (les valeurs restent celles des donnees : les filtres ne changent pas)
    lab <- function(raw) { raw <- unique(raw[nzchar(raw) & !is.na(raw)]); raw <- raw[order(tv(raw))]; c(setNames("All", tv("All")), setNames(raw, tv(raw))) }
    sel <- function(id) { s <- isolate(input[[id]]); if (is.null(s)) "All" else s }
    updateSelectInput(session, "f_path", choices = lab(reg$pathogen_v2), selected = sel("f_path"))
    updateSelectInput(session, "f_scope", choices = lab(reg$geo_scope_v2), selected = sel("f_scope"))
    updateSelectInput(session, "f_rcc", choices = lab(ref$rcc), selected = sel("f_rcc"))
    updateSelectInput(session, "a_rcc", choices = lab(ref$rcc), selected = sel("a_rcc"))
    updateSelectInput(session, "a_path", choices = lab(alerts$pathogen), selected = sel("a_path"))
    aud <- c("africa_cdc", "moh", "rcc", "partner", "analyst"); lv <- c("low", "medium", "high"); tr <- c("immediate", "weekly", "monthly")
    updateSelectInput(session, "a_aud", choices = setNames(aud, tv(aud)), selected = isolate(input$a_aud))
    updateSelectInput(session, "a_lvl", choices = setNames(lv, tv(lv)), selected = isolate(input$a_lvl))
    updateCheckboxGroupInput(session, "a_tier", choices = setNames(tr, tv(tr)), selected = isolate(input$a_tier), inline = TRUE)
  })
  fd <- reactive({
    d <- reg
    if (!isTRUE(input$f_cand)) d <- d %>% filter(retained)
    d <- d %>% filter(is.na(year) | (year >= input$f_year[1] & year <= input$f_year[2]))
    if (input$f_path != "All") d <- d %>% filter(pathogen_v2 == input$f_path)
    if (input$f_tier != "All") d <- d %>% filter(evidence_tier == input$f_tier)
    if (input$f_scope != "All") d <- d %>% filter(geo_scope_v2 == input$f_scope)
    if (input$f_ctry != "All") d <- d %>% filter(grepl(input$f_ctry, countries_name, fixed = TRUE))
    if (input$f_rcc != "All") {
      ids <- expl(d) %>% left_join(ref, by = c("country1" = "country")) %>% filter(rcc == input$f_rcc) %>% pull(id)
      d <- d %>% filter(id %in% ids)
    }
    d
  })
  bar <- function(d, col, fill = "#1A5632", n = 12, flip = TRUE) {
    d <- d %>% filter(nzchar(.data[[col]])); d[[col]] <- tvp(d[[col]]); d <- d %>% count(.data[[col]], sort = TRUE) %>% head(n)
    validate(need(nrow(d) > 0, "-"))
    p <- ggplot(d, aes(reorder(.data[[col]], n), n)) + geom_col(fill = fill) + labs(x = NULL, y = NULL) + th
    if (flip) p + coord_flip() else p
  }
  observeEvent(input$reset_filters, {
    updateSliderInput(session, "f_year", value = year_default)
    for (id in c("f_path", "f_tier", "f_rcc", "f_ctry", "f_scope")) updateSelectInput(session, id, selected = "All")
    updateCheckboxInput(session, "f_cand", value = FALSE)
  })
  output$k1 <- renderValueBox(valueBox(nrow(fd()), "Studies retained", icon = icon("book"), color = "green"))
  output$k2 <- renderValueBox(valueBox(sum(fd()$evidence_tier %in% c("T3", "T4")), "Evidence T3 or higher", icon = icon("check"), color = "olive"))
  output$k3 <- renderValueBox(valueBox(n_distinct(expl(fd())$country1), "Countries covered", icon = icon("flag"), color = "yellow"))
  output$k4 <- renderValueBox(valueBox(n_distinct(fd()$pathogen_v2[nzchar(fd()$pathogen_v2)]), "Diseases covered", icon = icon("virus"), color = "orange"))
  # chiffres lus par la demo audio (calcules meme quand l'onglet Overview est masque)
  output$at_stats <- renderText({
    d <- fd(); e <- expl(d)
    paste(nrow(d), sum(d$evidence_tier %in% c("T3", "T4")), n_distinct(e$country1), n_distinct(d$pathogen_v2[nzchar(d$pathogen_v2)]), sep = "|")
  })
  outputOptions(output, "at_stats", suspendWhenHidden = FALSE)
  output$p_path <- renderPlot(bar(fd(), "pathogen_v2"))
  output$p_tier <- renderPlot({
    d <- fd() %>% filter(evidence_tier %in% c("T0", "T1", "T2", "T3", "T4")) %>% count(evidence_tier); validate(need(nrow(d) > 0, "-"))
    d$evidence_tier <- factor(d$evidence_tier, levels = c("T0", "T1", "T2", "T3", "T4"))
    ggplot(d, aes(evidence_tier, n, fill = evidence_tier)) + geom_col() + geom_text(aes(label = n), vjust = -0.4, size = 4) +
      scale_fill_manual(values = c(T0 = "#B8C0BE", T1 = "#95A5A6", T2 = "#F0B323", T3 = "#2E8B57", T4 = "#1A5632"), guide = "none") +
      scale_y_continuous(expand = expansion(mult = c(0, 0.15))) + labs(x = NULL, y = NULL) + th
  })
  output$p_year <- renderPlot({ d <- fd() %>% filter(!is.na(year)) %>% count(year); validate(need(nrow(d) > 0, "-")); ggplot(d, aes(factor(year), n)) + geom_col(fill = "#F0B323") + labs(x = NULL, y = NULL) + th })
  output$p_class <- renderPlot(bar(fd(), "model_class_v2", "#2980B9", 8))

  output$t_inv <- renderDT({
    d <- fd() %>% mutate(Link = ifelse(nzchar(url), sprintf("<a href='%s' target='_blank'>open</a>", url), "")) %>%
      transmute(Year = year, Disease = tv(pathogen_v2), Countries = countries_name, Model = tv(model_class_v2), Evidence = evidence_tier, Title = title, Link)
    datatable(d, escape = FALSE, rownames = FALSE, options = list(pageLength = 15, scrollX = TRUE))
  })

  cnt <- reactive({ expl(fd()) %>% count(country1, name = "n") })
  output$map_af <- renderLeaflet({
    m <- leaflet(options = leafletOptions(minZoom = 3, maxZoom = 6)) %>%
      fitBounds(-20, -36, 54, 38) %>% setMaxBounds(-30, -42, 66, 44)
    if (is.null(geo)) return(m)
    p <- geo
    cn <- cnt(); rr <- ref %>% select(country, rcc_ref = rcc) %>% distinct(country, .keep_all = TRUE)
    df <- data.frame(tname = as.character(p$tname), rcc_geo = as.character(p$rcc), stringsAsFactors = FALSE) %>%
      left_join(rr, by = c("tname" = "country")) %>% left_join(cn, by = c("tname" = "country1"))
    df$rcc_f <- ifelse(!is.na(df$rcc_ref) & nzchar(df$rcc_ref), df$rcc_ref, ifelse(nzchar(df$rcc_geo), df$rcc_geo, "Unspecified"))
    df$n <- ifelse(is.na(df$n), 0L, as.integer(df$n))
    fill <- unname(rcc_colors[df$rcc_f]); fill[is.na(fill)] <- "#9AA0A6"
    pop <- paste0("<b>", df$tname, "</b><br/><b>", tv("RCC"), ":</b> ", tv(df$rcc_f), "<br/><b>", tv("Studies"), ":</b> ", df$n)
    m <- m %>% addPolygons(data = p, fillColor = fill, fillOpacity = 0.62, color = "#34495E", weight = 1, smoothFactor = 0.2, popup = pop, group = "RCC") %>%
      addLegend(position = "bottomleft", colors = unname(rcc_colors), labels = tv(names(rcc_colors)), title = "Africa CDC RCC", opacity = 0.9)
    pts <- df %>% filter(n > 0) %>% left_join(ref %>% select(country, lat, lon) %>% distinct(country, .keep_all = TRUE), by = c("tname" = "country")) %>% filter(!is.na(lat), !is.na(lon))
    if (nrow(pts) > 0) {
      m <- m %>% addCircleMarkers(lng = pts$lon, lat = pts$lat, radius = pmin(21, pmax(9, 4 + 1.8 * sqrt(pts$n))), fillColor = "#FFFFFF", fillOpacity = 0.93, color = "#1A5632", weight = 2.5,
                                  popup = paste0("<b>", pts$tname, "</b><br/><b>", tv("Studies"), ":</b> ", pts$n), label = paste0(pts$tname, ": ", pts$n), group = "Studies")
      m <- m %>% addLabelOnlyMarkers(lng = pts$lon, lat = pts$lat, label = as.character(pts$n), labelOptions = labelOptions(noHide = TRUE, textOnly = TRUE, direction = "center", style = list("color" = "#0F2E1B", "font-size" = "11px", "font-weight" = "800")))
      if (isTRUE(input$show_names)) m <- m %>% addLabelOnlyMarkers(lng = pts$lon, lat = pts$lat - 1.8, label = pts$tname, labelOptions = labelOptions(noHide = TRUE, textOnly = TRUE, direction = "center", style = list("color" = "#0F2E1B", "font-size" = "10px", "font-weight" = "700", "text-shadow" = "0 0 3px #FFFFFF, 0 0 3px #FFFFFF, 0 0 3px #FFFFFF")))
    }
    m
  })
  output$p_rcc <- renderPlot({
    d <- expl(fd()) %>% left_join(ref, by = c("country1" = "country")) %>% filter(!is.na(rcc), nzchar(rcc)) %>% count(rcc) %>% mutate(rcc = tvp(rcc))
    validate(need(nrow(d) > 0, "-")); ggplot(d, aes(reorder(rcc, n), n, fill = rcc)) + geom_col() + scale_fill_manual(values = rcol(), guide = "none") + coord_flip() + labs(x = NULL, y = NULL) + th
  })
  output$p_ctry <- renderPlot({ d <- cnt() %>% arrange(desc(n)) %>% head(12); validate(need(nrow(d) > 0, "-")); ggplot(d, aes(reorder(country1, n), n)) + geom_col(fill = "#8B1E2D") + coord_flip() + labs(x = NULL, y = NULL) + th })

  tiers <- c("T0", "T1", "T2", "T3", "T4")
  output$p_evmap <- renderPlot({
    d <- fd() %>% filter(nzchar(pathogen_v2), evidence_tier %in% tiers) %>%
      mutate(verif = case_when(grepl("^en attente", realization_status) ~ "1 Target in the future: to verify later",
                               grepl("^à vérifier", realization_status) ~ "2 Target year reached: verify now",
                               TRUE ~ "3 No target year: not time-bound")) %>% count(pathogen_v2, evidence_tier, verif) %>% mutate(pathogen_v2 = tvp(pathogen_v2), verif = tvp(verif))
    validate(need(nrow(d) > 0, "-"))
    ord <- d %>% group_by(pathogen_v2) %>% summarise(s = sum(n)) %>% arrange(desc(s)) %>% head(15)
    d <- d %>% filter(pathogen_v2 %in% ord$pathogen_v2); d$pathogen_v2 <- factor(d$pathogen_v2, levels = rev(ord$pathogen_v2)); d$evidence_tier <- factor(d$evidence_tier, levels = tiers)
    ggplot(d, aes(evidence_tier, pathogen_v2)) + geom_point(aes(size = n, fill = evidence_tier), shape = 21, color = "#263238", stroke = 0.5, alpha = 0.92) +
      geom_text(aes(label = n), size = 3, color = "#0F2E1B", fontface = "bold") + facet_wrap(~verif, nrow = 1) +
      scale_fill_manual(values = c(T0 = "#B8C0BE", T1 = "#95A5A6", T2 = "#F0B323", T3 = "#6BAA75", T4 = "#1A5632"), guide = "none") +
      scale_size_area(max_size = 15, guide = "none") + scale_x_discrete(drop = FALSE, position = "top") + labs(x = NULL, y = NULL) +
      th + theme(panel.grid.major = element_line(color = "#E6EAE8"), strip.text = element_text(face = "bold", size = 11), strip.background = element_rect(fill = "#EEF3F0", color = NA), axis.text.x = element_text(face = "bold"))
  })
  output$p_evtier <- renderPlot({
    d <- fd() %>% filter(evidence_tier %in% tiers) %>% count(evidence_tier); validate(need(nrow(d) > 0, "-"))
    d$evidence_tier <- factor(d$evidence_tier, levels = tiers)
    ggplot(d, aes(evidence_tier, n, fill = evidence_tier)) + geom_col() + geom_text(aes(label = n), vjust = -0.4, size = 4) +
      scale_fill_manual(values = c(T0 = "#B8C0BE", T1 = "#95A5A6", T2 = "#F0B323", T3 = "#2E8B57", T4 = "#1A5632"), guide = "none") + scale_y_continuous(expand = expansion(mult = c(0, 0.15))) + labs(x = NULL, y = NULL) + th
  })
  output$p_evbub <- renderPlot({
    d <- fd() %>% filter(nzchar(pathogen_v2), nzchar(model_class_v2)) %>% group_by(pathogen_v2, model_class_v2) %>% summarise(n = n(), hi = mean(evidence_tier %in% c("T3", "T4")), .groups = "drop") %>% mutate(pathogen_v2 = tvp(pathogen_v2), model_class_v2 = tvp(model_class_v2))
    validate(need(nrow(d) > 0, "-"))
    tp <- d %>% group_by(pathogen_v2) %>% summarise(s = sum(n)) %>% arrange(desc(s)) %>% head(12) %>% pull(pathogen_v2)
    d <- d %>% filter(pathogen_v2 %in% tp); d$pathogen_v2 <- factor(d$pathogen_v2, levels = rev(tp))
    ggplot(d, aes(model_class_v2, pathogen_v2, size = n, fill = hi)) + geom_point(shape = 21, color = "#34495E", stroke = 0.6) +
      scale_size_area(max_size = 16, breaks = c(1, 5, 15, 30), name = tvp("Studies")) + scale_fill_gradient(low = "#F0B323", high = "#1A5632", limits = c(0, 1), labels = percent, name = "T3+") +
      labs(x = NULL, y = NULL) + th + theme(axis.text.x = element_text(angle = 30, hjust = 1), legend.position = "right")
  })

  output$t_pred <- renderDT({
    d <- fd() %>% transmute(Disease = tv(pathogen_v2), Countries = countries_name, `Target year` = target_year_v2, Evidence = evidence_tier, Status = tv(realization_status), Title = title)
    datatable(d, rownames = FALSE, options = list(pageLength = 10, scrollX = TRUE))
  })
  output$p_real <- renderPlot(bar(fd(), "realization_status", "#F0B323", 8))
  output$p_target <- renderPlot({ d <- fd() %>% filter(nzchar(target_year_v2)) %>% mutate(t = as.character(as.integer(as.numeric(target_year_v2)))) %>% count(t); validate(need(nrow(d) > 0, "-")); ggplot(d, aes(t, n)) + geom_col(fill = "#2980B9") + labs(x = NULL, y = NULL) + th })

  output$p_heat <- renderPlot({
    d <- expl(fd()) %>% filter(nzchar(pathogen_v2)) %>% count(pathogen_v2, country1) %>% mutate(pathogen_v2 = tvp(pathogen_v2))
    validate(need(nrow(d) > 0, "-"))
    tp <- d %>% group_by(pathogen_v2) %>% summarise(s = sum(n)) %>% arrange(desc(s)) %>% head(12) %>% pull(pathogen_v2)
    tc <- d %>% group_by(country1) %>% summarise(s = sum(n)) %>% arrange(desc(s)) %>% head(15) %>% pull(country1)
    d <- d %>% filter(pathogen_v2 %in% tp, country1 %in% tc)
    ggplot(d, aes(country1, pathogen_v2, fill = n)) + geom_tile(color = "white") + geom_text(aes(label = n), size = 3.4) + scale_fill_gradient(low = "#E8F3EC", high = "#1A5632", guide = "none") + labs(x = NULL, y = NULL) + th + theme(axis.text.x = element_text(angle = 50, hjust = 1))
  })
  output$t_cov <- renderDT(datatable(cov %>% mutate(pathogene = tv(pathogene), etat_couverture = tv(etat_couverture)) %>% rename(Disease = pathogene, Country = pays, Studies = etudes, `Coverage state` = etat_couverture), rownames = FALSE, options = list(pageLength = 12, scrollX = TRUE)))
  output$p_scope <- renderPlot(bar(fd(), "geo_scope_v2", "#8B1E2D", 6))
  lead <- reactive(fd() %>% mutate(lead = case_when(africa_led == "True" ~ "Led from Africa (first or last author)",
                                                 no_african_affiliation == "True" ~ "No African affiliation",
                                                 nzchar(first_author) | nzchar(last_author) ~ "African co-author only", TRUE ~ "Unknown")))
  output$a1 <- renderValueBox({ d <- lead(); valueBox(sprintf("%.0f %%", 100 * mean(d$lead == "Led from Africa (first or last author)")), "Led from Africa (first or last author)", icon = icon("user-check"), color = "green") })
  output$a2 <- renderValueBox({ d <- lead(); valueBox(sprintf("%.0f %%", 100 * mean(d$lead == "African co-author only")), "African co-author only", icon = icon("handshake"), color = "yellow") })
  output$a3 <- renderValueBox({ d <- lead(); valueBox(sprintf("%.0f %%", 100 * mean(d$lead == "No African affiliation")), "No African affiliation", icon = icon("triangle-exclamation"), color = "red") })
  LCOL <- c("Led from Africa (first or last author)" = "#1A5632", "African co-author only" = "#F6C85F", "No African affiliation" = "#B3261E", "Unknown" = "#B8C0BE")
  output$p_led <- renderPlot({
    d <- lead() %>% filter(nzchar(pathogen_v2)) %>% count(pathogen_v2, lead) %>% mutate(pathogen_v2 = tvp(pathogen_v2), lead = tvp(lead)); validate(need(nrow(d) > 0, "-"))
    top <- d %>% group_by(pathogen_v2) %>% summarise(s = sum(n)) %>% arrange(desc(s)) %>% head(10) %>% pull(pathogen_v2)
    ggplot(d %>% filter(pathogen_v2 %in% top), aes(factor(pathogen_v2, levels = rev(top)), n, fill = lead)) + geom_col(position = "fill") + coord_flip() +
      scale_fill_manual(values = lcol(), name = NULL) + scale_y_continuous(labels = percent) + labs(x = NULL, y = NULL) + th + theme(legend.position = "bottom", legend.text = element_text(size = 8)) + guides(fill = guide_legend(nrow = 2))
  })
  output$p_led_year <- renderPlot({
    d <- lead() %>% filter(!is.na(year)) %>% count(year, lead) %>% mutate(lead = tvp(lead)); validate(need(nrow(d) > 0, "-"))
    ggplot(d, aes(factor(year), n, fill = lead)) + geom_col(position = "fill") + scale_fill_manual(values = lcol(), name = NULL) + scale_y_continuous(labels = percent) + labs(x = NULL, y = NULL) + th + theme(legend.position = "bottom")
  })
  output$map_mod <- renderLeaflet({
    m <- leaflet(options = leafletOptions(minZoom = 3, maxZoom = 6)) %>% fitBounds(-20, -36, 54, 38) %>% setMaxBounds(-30, -42, 66, 44)
    if (!is.null(geo)) m <- m %>% addPolygons(data = geo, fillColor = "#F4F6F5", fillOpacity = 1, color = "#6B7C75", weight = 1, smoothFactor = 0.2)
    iso <- fd()$author_countries_africa; iso <- unlist(strsplit(iso[nzchar(iso)], "[|;]")); iso <- trimws(iso); iso <- iso[nzchar(iso)]
    if (!length(iso)) return(m)
    cnt <- as.data.frame(table(iso), stringsAsFactors = FALSE); names(cnt) <- c("iso3", "n")
    pts <- cnt %>% left_join(ref %>% select(country, iso3, lat, lon, rcc) %>% distinct(iso3, .keep_all = TRUE), by = "iso3") %>% filter(!is.na(lat))
    if (!nrow(pts)) return(m)
    col <- unname(rcc_colors[pts$rcc]); col[is.na(col)] <- "#9AA0A6"
    m %>% addCircleMarkers(lng = pts$lon, lat = pts$lat, radius = pmin(30, pmax(7, 3 + 1.1 * sqrt(pts$n))), fillColor = col, fillOpacity = 0.85, color = "#263238", weight = 1,
                           popup = paste0("<b>", pts$country, "</b><br/>", tv("Studies with an author affiliated here: "), pts$n), label = paste0(pts$country, ": ", pts$n)) %>%
      addLegend(position = "bottomleft", colors = unname(rcc_colors), labels = tv(names(rcc_colors)), title = "Africa CDC RCC", opacity = 0.9)
  })
  output$t_prisma <- renderDT(datatable(prisma %>% mutate(etape = tv(etape)) %>% rename(Step = etape, N = n), rownames = FALSE, options = list(dom = "t", pageLength = 20, ordering = FALSE)))

  observeEvent(input$a_aud, {
    a <- AUD[[input$a_aud]]; updateCheckboxGroupInput(session, "a_tier", selected = a$t); updateSelectInput(session, "a_lvl", selected = a$l)
  })
  al <- reactive({
    d <- alerts %>% filter(alert_tier %in% input$a_tier, LVLN[priority_level] >= LVLN[input$a_lvl])
    if (input$a_path != "All") d <- d %>% filter(pathogen == input$a_path)
    sel <- if (input$a_ctry != "All") input$a_ctry else if (input$a_rcc != "All") ref$country[ref$rcc == input$a_rcc] else NULL
    if (!is.null(sel) && nrow(d)) {
      keep <- vapply(strsplit(d$countries, ";"), function(x) { x <- trimws(x); x <- x[nzchar(x)]; length(x) == 0 || length(x) > 3 || any(x %in% sel) }, logical(1))
      d <- d[keep, ]
    }
    d %>% arrange(desc(score))
  })
  output$t_alr <- renderDT(datatable(al() %>% transmute(Priority = tv(priority_level), Disease = tv(pathogen), Countries = countries, Evidence = evidence_tier, Title = title), rownames = FALSE, options = list(pageLength = 8, scrollX = TRUE)))
  output$mail_prev <- renderUI({
    d <- head(al(), 3)
    if (!nrow(d)) return(tags$p("-"))
    cards <- lapply(seq_len(nrow(d)), function(i) {
      r <- d[i, ]; col <- if (r$priority_level == "high") "#b42318" else "#b54708"
      tags$div(style = paste0("border-left:4px solid ", col, ";padding:8px 12px;margin:8px 0;background:#fafafa"),
        tags$div(style = paste0("font-size:12px;font-weight:bold;color:", col), paste(tv(r$priority_level), "·", tv(r$pathogen))),
        tags$div(style = "font-size:14px;margin:2px 0", tags$a(href = r$url, target = "_blank", r$title)),
        tags$div(style = "font-size:12px;color:#333", paste0(r$countries, " · ", tv(r$model_class), " · ", r$evidence_tier)),
        tags$div(style = "font-size:11px;color:#555;font-style:italic", trs(r$signal_detail)))
    })
    tagList(tags$div(class = "no-tr", style = "font-size:12px;color:#555", paste0("[PREIS-Modeling] ", nrow(al()), " · ", input$a_aud)), cards,
            tags$p(style = "font-size:11px;color:#555", CAV), tags$p(style = "font-size:11px;color:#b54708", "Sending is disabled (simulation). This is a preview, nothing was sent."))
  })

  output$b1 <- renderValueBox(valueBox(nrow(btE), "Forecasts compared with observations", color = "green"))
  output$b2 <- renderValueBox(valueBox(if (nrow(btE)) sprintf("%.2f", median(btE$ratio, na.rm = TRUE)) else "NA", "Median observed / predicted", color = "yellow"))
  output$b3 <- renderValueBox(valueBox(sum(btE$ratio < 1, na.rm = TRUE), "Overestimates (ratio below 1)", color = "red"))
  output$p_bt <- renderPlot({
    validate(need(nrow(btE) > 0, "-"))
    d <- btE %>% arrange(ratio) %>% mutate(id = factor(record_id, levels = record_id), verdict = tvp(verdict))
    ggplot(d, aes(id, ratio, fill = verdict)) + geom_col() + geom_hline(yintercept = 1, linetype = 2) + scale_fill_manual(values = vcol(), drop = FALSE) + labs(x = NULL, y = NULL, fill = NULL) + th + theme(axis.text.x = element_text(angle = 60, hjust = 1))
  })
  output$t_bt <- renderDT(datatable(btE %>% transmute(ID = record_id, Country = country, Model = model_class, Group = group_id, Predicted = point, Observed = observed, Ratio = round(ratio, 2), Days = horizon_days, Verdict = tv(verdict)), rownames = FALSE, options = list(pageLength = 10, scrollX = TRUE)))

  output$dl_reg <- downloadHandler("preis_modeling_studies.csv", function(f) write_csv(fd(), f))
  output$dl_alr <- downloadHandler("preis_modeling_alerts.csv", function(f) write_csv(al(), f))
  output$dl_bt <- downloadHandler("preis_modeling_backtest.csv", function(f) write_csv(btE, f))
}
shinyApp(ui, server)
