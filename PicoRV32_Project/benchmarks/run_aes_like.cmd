@echo off
cd /d "%~dp0"
"C:\Python311\python.exe" run.py aes_like --simulator iverilog --trace %*
