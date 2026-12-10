@echo off
setlocal
cd /d "%~dp0"
for %%i in ("%CD%") do set "archive=%%~nxi.zip"
rem Export the committed project to keep local Terraform state out of the ZIP.
git archive --format=zip --output="%archive%" HEAD
if errorlevel 1 exit /b 1
echo Exported committed files to %archive%
