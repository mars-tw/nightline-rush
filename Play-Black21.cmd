@echo off
cd /d "%~dp0"
node --disable-warning=ExperimentalWarning server\preview.mjs --black21 --tour
if errorlevel 1 pause
