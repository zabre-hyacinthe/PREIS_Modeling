@echo off
setlocal EnableDelayedExpansion
cd /d D:\PREIS_MODEL_TRACKER
set "RS="
for /f "delims=" %%D in ('dir /b /ad /o-n "C:\Program Files\R\R-*" 2^>nul') do (
  if not defined RS if exist "C:\Program Files\R\%%D\bin\Rscript.exe" set "RS=C:\Program Files\R\%%D\bin\Rscript.exe"
)
if not defined RS (
  echo ERREUR : Rscript.exe introuvable sous C:\Program Files\R
  pause & exit /b 1
)
echo Utilise : %RS%
echo Deploiement vers https://zrhyacinthepreis26.shinyapps.io/modeling/ ...
"%RS%" deploy_dashboard.R %1
echo.
echo Code de sortie : %ERRORLEVEL%
pause
