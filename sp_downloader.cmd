::@echo off

:: StreetPerfect Download API Script, Dec 2026
:: This script downloads the latest StreetPerfect database files and software from the StreetPerfect.com download API. 
::
:: First parameter is your StreetPerfect.com download key - generated on the StreetPerfect.com support page
::
:: Second parameter is the file key to download (std-db, poc-db, std-ind, server-lin-x64, server-lin-arm64)
:: downlaod file key (for all possible keeys see https://api.streetperfect.com/api/download/ )
:: std-db             - the standard Canadian database file (api correction)
:: poc-db             - the point-of-call Canadian database file (batch only)
:: std-ind            - the standard Canadian index file (typeahead)
:: server-lin-x64     - the Linux x64 (Intel) server software
:: server-lin-arm64   - the Linux arm64 server software
::
:: Third parameter is the output filename (optional) - if not specified, the filename from the API will be used
::

:: JQ is required for this script to run, https://jqlang.org, 
:: install with winget run:  winget install -e --id jqlang.jq


:: these are set from parameters
set SP_DOWNLOAD_KEY=
set SP_FILE_KEY=std-db
set SP_OUT_FILENAME=

:: add --ssl-no-revoke to the curl opts if you are getting SSL errors (usually caused by YOUR firewall packet inspection)
set CURL_OPTS=--no-progress-meter --create-dirs

:: only for testing
set SP_FILE_INFO_JSON=spfileinfo.json
set HOST=https://api.streetperfect.com
::set HOST=http://192.168.1.20:8000


if not "%~1"=="" (
    set SP_DOWNLOAD_KEY=%~1
)

if not defined SP_DOWNLOAD_KEY (
    echo Your SP Download Key is required. Please provide a valid key as the first parameter.
    exit /b 1
)

:: download file key - parameter 2 (std-db, poc-db, std-ind, server-lin-x64, server-lin-arm64)
if not "%~2"=="" (
    set SP_FILE_KEY=%~2
)

:: output filename - parameter 3
if not "%~3"=="" (
    set SP_OUT_FILENAME=%~3
)

:: grab the file info for jq
curl %CURL_OPTS% -fs -w "%%{onerror}Error (%%{exitcode}): %%{errormsg}\n" "%HOST%/api/Download/" -H "X-Api-Key: %SP_DOWNLOAD_KEY%" --output %SP_FILE_INFO_JSON%

if not exist "%SP_FILE_INFO_JSON%" (
    echo "Failed to download SP File Info from %HOST%/api/download/"
    exit /b 2
)

for %%F in ("%SP_FILE_INFO_JSON%") do (
    if %%~zF GTR 0 (
        echo %%~nxF created successfully.
    ) else (
        echo "%%~nxF" is empty! ^(0 bytes^).
        exit /b 2
    )
)

for /f "delims=" %%i in ('jq -r ".[\"%SP_FILE_KEY%\"].hash" %SP_FILE_INFO_JSON%') do set "sp_file_hash=%%i"
for /f "delims=" %%i in ('jq -r ".[\"%SP_FILE_KEY%\"].filename" %SP_FILE_INFO_JSON%') do set "sp_filename=%%i"
for /f "delims=" %%i in ('jq -r ".[\"%SP_FILE_KEY%\"].available" %SP_FILE_INFO_JSON%') do set "file_available=%%i"

::echo File hash= %sp_file_hash%, filename= %sp_filename%, available= %file_available%

if "%sp_file_hash%" == "null" (
    echo "Failed to retrieve hash for file key (bad key?): %SP_FILE_KEY%"
    exit /b 1
)

if /i "%file_available%"=="null" set "file_available="
if "%file_available%" == "" (
    echo "Warning: File shows as not available for download (contact support if this is not expected): %SP_FILE_KEY%"
)


if "%SP_OUT_FILENAME%" == "" (
    set SP_OUT_FILENAME=%sp_filename%
)
del /f /q "%SP_OUT_FILENAME%" 2>nul

echo Downloading %sp_filename% from %HOST% to %SP_OUT_FILENAME%

curl %CURL_OPTS% -fs -w "%%{onerror}Error (%%{exitcode}): %%{errormsg}\n" "%HOST%/api/Download/%SP_FILE_KEY%" -H "X-Api-Key: %SP_DOWNLOAD_KEY%" --output "%SP_OUT_FILENAME%"


:: Check if the downloaded file exists
if not exist "%SP_OUT_FILENAME%" (
	echo Failed to download %SP_OUT_FILENAME%
	exit /b -1
)

:: Check if the downloaded file is zero bytes
FOR %%i IN ("%SP_OUT_FILENAME%") do (
	if "%%~zi"=="0" (
		echo  Failed to download %SP_OUT_FILENAME%  -- zero bytes
		exit /b -2
	)
)

set file_hash=
for /f "skip=1 delims=" %%H in ('certutil -hashfile "%SP_OUT_FILENAME%" SHA256') do (
    if not defined file_hash set "file_hash=%%H"
)

if "%file_hash%" NEQ "%sp_file_hash%" (
    echo "File hashes do not match!  expected= %sp_file_hash%  actual= %file_hash%"
    exit /b -3
) 

echo %SP_OUT_FILENAME% successfully downloaded and hashes match! 
