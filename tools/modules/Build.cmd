@echo off
setlocal
if "%~1"=="" (
 echo Drop a vehicle recipe JSON on this file.
 pause
 exit /b 2
)
python -B -X utf8 "%~dp0compose.py" "%~dp0." "%~f1" "%~dpn1.glb"
if errorlevel 1 pause
endlocal
