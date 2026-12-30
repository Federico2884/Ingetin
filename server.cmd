@echo off
setlocal
cd /d "%~dp0"
if exist "backend\go.mod" (
  if exist ".tools\go\bin\go.exe" set "PATH=%CD%\.tools\go\bin;%PATH%"
  where go >nul 2>&1 || (echo Pasang Go terlebih dahulu. & exit /b 1)
) else (
  if not exist "ingetin-server.exe" (echo File ingetin-server.exe tidak ditemukan. & exit /b 1)
  if /i "%~1"=="test" (echo Jalankan test dari folder source code. & exit /b 1)
)
if not exist ".env" (echo Buat file .env sesuai README. & exit /b 1)
set "POSTGRES_PASSWORD="
for /f "tokens=1,* delims==" %%A in (.env) do @if "%%A"=="POSTGRES_PASSWORD" set "POSTGRES_PASSWORD=%%B"
if not defined POSTGRES_PASSWORD (echo Isi POSTGRES_PASSWORD pada .env. & exit /b 1)
docker compose up -d --wait || exit /b 1
set "DATABASE_URL=host=127.0.0.1 port=5433 user=ingetin password=%POSTGRES_PASSWORD% dbname=ingetin sslmode=disable"
if not exist "backend\go.mod" goto binary
cd backend
if /i "%~1"=="test" (
  go test -count=1 ./...
) else (
  go run .
)
exit /b %errorlevel%

:binary
".\ingetin-server.exe"
