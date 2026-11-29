# Deploie le tableau de bord PREIS-Modeling sur shinyapps.io (compte zrhyacinthepreis26).
# Deux usages, meme script :
#   - en local : DEPLOY_DASHBOARD.cmd (compte deja configure par rsconnect) ;
#   - dans GitHub Actions (.github/workflows/deploy_dashboard.yml) : secrets SHINYAPPS_NAME / SHINYAPPS_TOKEN / SHINYAPPS_SECRET.
# Les donnees du tableau de bord sont lues directement dans les sorties du pipeline (donc toujours a jour).
# Les noms de premiers/derniers auteurs sont masques dans la copie deployee (visibilite des noms : decision en attente).
suppressPackageStartupMessages({ library(readr); library(rsconnect) })
root <- if (file.exists(file.path(getwd(), "dashboard_shiny", "app.R"))) normalizePath(getwd(), winslash = "/") else "D:/PREIS_MODEL_TRACKER"
src <- file.path(root, "dashboard_shiny")
stage <- file.path(tempdir(), "preis_modeling_app")
unlink(stage, recursive = TRUE); dir.create(file.path(stage, "data"), recursive = TRUE); dir.create(file.path(stage, "www"))
file.copy(file.path(src, "app.R"), stage)
file.copy(file.path(src, "www", "i18n.js"), file.path(stage, "www"))
# fichiers statiques du tableau de bord (carte, referentiel pays)
for (f in c("africa.geojson", "country_ref.csv")) file.copy(file.path(src, "data", f), file.path(stage, "data"))
# donnees vivantes : sorties du pipeline (repli sur la copie du dossier dashboard_shiny/data si absente)
live <- c("modeling_register.csv" = "hub_export/modeling_register.csv",
          "backtest_scored.csv" = "data/backtest/backtest_scored.csv",
          "convergence_coverage.csv" = "data/derived/convergence_coverage.csv",
          "alert_candidates.csv" = "data/alerting/alert_candidates.csv",
          "prisma_flow.csv" = "data/derived/prisma_flow.csv")
for (nm in names(live)) {
  p <- file.path(root, live[[nm]]); if (!file.exists(p)) p <- file.path(src, "data", nm)
  if (!file.exists(p)) stop("Fichier de donnees introuvable : ", nm)
  file.copy(p, file.path(stage, "data", nm), overwrite = TRUE)
}
for (f in list.files(file.path(stage, "data"), pattern = "\\.csv$", full.names = TRUE)) {
  d <- read_csv(f, col_types = cols(.default = col_character()), na = character(), progress = FALSE)
  for (col in intersect(c("first_author", "last_author"), names(d))) d[[col]] <- ifelse(nzchar(d[[col]]), "(hidden)", "")
  write_csv(d, f, na = "")
}
chk <- unlist(lapply(list.files(file.path(stage, "data"), pattern = "\\.csv$", full.names = TRUE), function(f) { d <- read_csv(f, col_types = cols(.default = col_character()), na = character(), progress = FALSE); if ("first_author" %in% names(d)) setdiff(unique(d$first_author), c("", "(hidden)")) else NULL }))
if (length(chk)) stop("Des noms d'auteurs subsistent : deploiement annule.")
# garde-fou : aucune adresse e-mail dans les fichiers deployes
mail <- unlist(lapply(list.files(file.path(stage, "data"), pattern = "\\.csv$", full.names = TRUE), function(f) any(grepl("[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+\\.[A-Za-z]{2,}", readLines(f, warn = FALSE, encoding = "UTF-8")))))
if (any(mail)) stop("Une adresse e-mail figure dans les donnees : deploiement annule.")

args <- commandArgs(TRUE)
nm <- if (length(args) >= 1 && nzchar(args[1])) args[1] else "modeling"
acct <- Sys.getenv("SHINYAPPS_NAME", "zrhyacinthepreis26"); if (!nzchar(acct)) acct <- "zrhyacinthepreis26"
if (nzchar(Sys.getenv("SHINYAPPS_TOKEN")) && nzchar(Sys.getenv("SHINYAPPS_SECRET"))) {
  setAccountInfo(name = acct, token = Sys.getenv("SHINYAPPS_TOKEN"), secret = Sys.getenv("SHINYAPPS_SECRET"))
}
cat("Noms masques, aucune adresse. Deploiement vers l'application :", nm, "(compte", acct, ")\n")
err <- NULL
ok <- tryCatch({ deployApp(appDir = stage, appName = nm, appTitle = "PREIS-Modeling", account = acct, forceUpdate = TRUE, launch.browser = FALSE); TRUE },
               error = function(e) { err <<- conditionMessage(e); cat("\nECHEC :", err, "\n"); FALSE })
if (!ok) {
  # Le conseil sur la limite d'applications n'est affiche que si l'erreur la concerne vraiment
  if (grepl("limit|maximum|quota|too many", err, ignore.case = TRUE)) {
    cat("\nVos applications actuelles sur shinyapps.io (limite du compte atteinte ?) :\n")
    try(print(as.data.frame(applications(acct))[, c("name", "status", "url")], row.names = FALSE))
    cat("\nSupprimez ou archivez une application inutile sur https://www.shinyapps.io/admin/#/applications/all puis relancez.\n")
  } else {
    cat("\nCause : voir la ligne ECHEC ci-dessus (ce n'est pas la limite d'applications).\n")
  }
  quit(status = 1)
}
cat("\nDEPLOY_OK\nLien : https://", acct, ".shinyapps.io/", nm, "/\n", sep = "")
