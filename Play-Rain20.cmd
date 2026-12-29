@echo off
cd /d "%~dp0"
node --disable-warning=ExperimentalWarning tools\start-rain20.mjs
if errorlevel 1 pause
