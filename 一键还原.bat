@echo off
chcp 65001 >nul
title Antigravity 还原
cd /d "%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0antigravity-zh.ps1" restore
echo.
pause