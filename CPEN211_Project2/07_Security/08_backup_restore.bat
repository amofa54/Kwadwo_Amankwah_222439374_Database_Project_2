@echo off
REM =====================================================================
REM CPEN 211: Database System Design - Project 2
REM Script 08: Database backup and restoration (Task 5)
REM
REM Double-click this file, or run it from Command Prompt.
REM If your PostgreSQL is not version 19, change the number in PGBIN.
REM =====================================================================

set PGBIN=C:\Program Files\PostgreSQL\19\bin
set PGHOST=localhost
set PGPORT=5432
set PGUSER=postgres
set BACKUP=%USERPROFILE%\Desktop\hospital_db_backup.dump

echo.
set /p PGPASSWORD=Enter the postgres password:
echo.

echo ===== STEP 1: BACKUP hospital_db to %BACKUP% =====
"%PGBIN%\pg_dump.exe" --format=custom --verbose --file="%BACKUP%" hospital_db
if errorlevel 1 goto failed
echo.
dir "%BACKUP%"
echo.

echo ===== STEP 2: CREATE an empty database hospital_db_restored =====
"%PGBIN%\dropdb.exe" --if-exists hospital_db_restored
"%PGBIN%\createdb.exe" hospital_db_restored
if errorlevel 1 goto failed

echo ===== STEP 3: RESTORE the backup into hospital_db_restored =====
"%PGBIN%\pg_restore.exe" --verbose --dbname=hospital_db_restored "%BACKUP%"
if errorlevel 1 goto failed
echo.

echo ===== STEP 4: VERIFY - row counts in the restored copy =====
"%PGBIN%\psql.exe" -d hospital_db_restored -c "SELECT 'patient' AS table_name, COUNT(*) FROM patient UNION ALL SELECT 'appointment', COUNT(*) FROM appointment UNION ALL SELECT 'bill', COUNT(*) FROM bill UNION ALL SELECT 'payment', COUNT(*) FROM payment;"

echo.
echo ===== BACKUP AND RESTORE COMPLETED SUCCESSFULLY =====
goto end

:failed
echo.
echo ***** Something failed. Check the password and the PGBIN folder above. *****

:end
set PGPASSWORD=
pause
