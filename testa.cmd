@echo off
rem Kor samma kontroller som Kursappen och autorattningen pa GitHub, och skriver resultatet.
rem   testa.cmd 05        en ovning
rem   testa.cmd 05 06     flera ovningar
rem   testa.cmd           alla ovningar (tar en stund)
chcp 65001 >nul
cd /d "%~dp0"
set PYTHONIOENCODING=utf-8
where py >nul 2>nul && (py -3 verktyg\kursappen\app.py --testa %*) || (python verktyg\kursappen\app.py --testa %*)
