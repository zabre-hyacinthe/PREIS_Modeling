# Deploie le tableau de bord PREIS-Modeling sur shinyapps.io (compte zrhyacinthepreis26)
# Les noms de premiers/derniers auteurs sont masques dans la copie deployee (visibilite des noms : decision en attente).
suppressPackageStartupMessages({ library(readr); library(rsconnect) })
src <- "D:/PREIS_MODEL_TRACKER/dashboard_shiny"
stage <- file.path(tempdir(), "preis_modeling_app")
unlink(stage, recursive = TRUE); dir.create(file.path(stage, "data"), recursive = TRUE); dir.create(file.path(stage, "www"))
file.copy(file.path(src, "app.R"), stage)
file.copy(file.path(src, "www", "i18n.js"), file.path(stage, "www"))
for (f in list.files(file.path(src, "data"), full.names = TRUE)) file.copy(f, file.path(stage, "data"))
for (f in list.files(file.path(stage, "data"), pattern = "\\.csv$", full.names = TRUE)) {
  d <- read_csv(f, col_types = cols(.default = col_character()), na = character(), progress = FALSE)
  for (col in intersect(c("first_author", "last_author"), names(d))) d[[col]] <- ifelse(nzchar(d[[col]]), "(hidden)", "")
  write_csv(d, f, na = "")
}
chk <- unlist(lapply(list.files(file.path(stage, "data"), pattern = "\\.csv$", full.names = TRUE), function(f) { d <- read_csv(f, col_types = cols(.default = col_character()), na = character(), progress = FALSE); if ("first_author" %in% names(d)) setdiff(unique(d$first_author), c("", "(hidden)")) else NULL }))
if (length(chk)) stop("Des noms d'auteurs subsistent : deploiement annule.")
args <- commandArgs(TRUE)
nm <- if (length(args) >= 1 && nzchar(args[1])) args[1] else "modeling"
cat("Noms masques. Deploiement vers l'application :", nm, "\n")
ok <- tryCatch({ deployApp(appDir = stage, appName = nm, appTitle = "PREIS-Modeling", account = "zrhyacinthepreis26", forceUpdate = TRUE); TRUE },
               error = function(e) { cat("\nECHEC :", conditionMessage(e), "\n"); FALSE })
if (!ok) {
  cat("\nVos applications actuelles sur shinyapps.io (limite du compte atteinte ?) :\n")
  try(print(as.data.frame(applications("zrhyacinthepreis26"))[, c("name", "status", "url")], row.names = FALSE))
  cat("\nSupprimez ou archivez une application inutile sur https://www.shinyapps.io/admin/#/applications/all puis relancez DEPLOY_DASHBOARD.cmd.\n")
  quit(status = 1)
}
cat("\nLien : https://zrhyacinthepreis26.shinyapps.io/", nm, "/\n", sep = "")
