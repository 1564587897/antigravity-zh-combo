@echo off
chcp 65001 >nul
title Antigravity 一键汉化
cd /d "%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0antigravity-zh.ps1" install -WithGravMate
echo.
pause