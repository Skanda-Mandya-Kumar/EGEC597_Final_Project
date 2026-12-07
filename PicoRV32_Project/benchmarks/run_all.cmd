@echo off
cd /d "%~dp0"
"C:\Python311\python.exe" run.py all --local-scale 1 --simulator iverilog --trace %*
