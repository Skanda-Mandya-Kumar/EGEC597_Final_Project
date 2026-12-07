@echo off
cd /d "%~dp0"
"C:\Python311\python.exe" run.py embench --kernel crc32 --local-scale 1 --simulator iverilog --trace %*
