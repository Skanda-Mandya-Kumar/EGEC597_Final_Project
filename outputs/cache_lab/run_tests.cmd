@echo off
setlocal
set "VIVADO=C:\Xilinx\Vivado\2021.1\bin"
cd /d "%~dp0"
if not exist work mkdir work
cd work
call "%VIVADO%\xvlog.bat" ..\rtl\cache.v ..\rtl\backing_memory.v ..\rtl\cache_soc_top.v ..\rtl\picorv32.v ..\sim\tb_cache.v ..\sim\tb_cache_soc.v
if errorlevel 1 exit /b 1
call "%VIVADO%\xelab.bat" work.tb_cache -s cache_test
if errorlevel 1 exit /b 1
call "%VIVADO%\xsim.bat" cache_test -runall -log cache_test.log
if errorlevel 1 exit /b 1
findstr /c:"FAIL:" cache_test.log >nul
if not errorlevel 1 exit /b 1
findstr /c:"PASS: all cache configurations" cache_test.log >nul
if errorlevel 1 exit /b 1
call "%VIVADO%\xelab.bat" work.tb_cache_soc -s cpu_test
if errorlevel 1 exit /b 1
call "%VIVADO%\xsim.bat" cpu_test -runall -log cpu_test.log
if errorlevel 1 exit /b 1
findstr /c:"FAIL:" cpu_test.log >nul
if not errorlevel 1 exit /b 1
findstr /c:"PASS: cached PicoRV32" cpu_test.log >nul
if errorlevel 1 exit /b 1
python ..\summarize.py cache_test.log ..\metrics.csv
