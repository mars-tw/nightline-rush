@echo off
cd /d "%~dp0"
node --disable-warning=ExperimentalWarning server\preview.mjs %*
if errorlevel 1 pause
