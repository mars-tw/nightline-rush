@echo off
cd /d "%~dp0"
call Play.cmd --modular --tour --atlas --arcade --spec %*
