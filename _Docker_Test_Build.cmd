@echo off

:: StreetPerfect Docker build test script, Bill Miller StreetPerfect Dec 2026
:: This script requires Docker Desktop installed with Linux containers enabled
:: https://www.docker.com/products/docker-desktop/
::
:: JQ is also required (for parsing json from batch file)
:: https://jqlang.org/download/
::
:: You will also need your StreetPerfect download key (not an api key)
:: this can be generated from the main menu on the support page at https://StreetPerfect.com/support/
::
:: finally set the variable SP_DOWNLOAD_KEY= your download key
:: or you can set your download key to an environment variable on your computer as my_sp_download_key
:: currently SP_DOWNLOAD_KEY=%my_sp_download_key%  -- is looking for my_sp_download_key

setlocal enabledelayedexpansion
pushd "%~dp0"
set our_root=%~dp0
set DOCKER_BUILDKIT=1

set name=sp-webapi-server
set image_latest=%name%:latest
set container=c-%name%

:: set SP_DOWNLOAD_KEY to YOUR StreetPerfect.com download key 
set SP_DOWNLOAD_KEY=%my_sp_download_key% 
:: local folder we copy the SP files into - keeps git from crowing about them
:: the YAML build doesn't worry about the subdir
set SP_FILES_DIR=spfiles
set DOCKERFILE=StreetPerfect.dockerfile

set APPSETTINGS=%SP_FILES_DIR%\appsettings.Production.json
set SPINI=%SP_FILES_DIR%\StreetPerfectAddressAccuracy_docker.Ini

set image=sp-webapi-test
set image_latest=%image%:latest
set container=c-%image%

:: set the architecture to build for, either arm64 or amd64
set ARCH=amd64

::the SP_ARCH name for SP is determined from ARCH
if "%ARCH%" == "arm64" (
    set SP_ARCH=arm64
) else (
    set SP_ARCH=x64
)

echo ARCH = %ARCH%, SP_ARCH = %SP_ARCH%
pause

docker stop %container%
docker rm --force  %container%

call :SpDownload std-db StreetPerfect_Std.dbz
call :SpDownload std-ind StreetPerfect_Std.indz
call :SpDownload prerelease-server-lin-%SP_ARCH% streetperfect_%SP_ARCH%.tar.gz

if not exist "%SP_FILES_DIR%\StreetPerfect\" (
    pushd "%SP_FILES_DIR%"
    tar -xvzf streetperfect_%SP_ARCH%.tar.gz
    popd
)

:: other build args --no-cache  --progress plain  linux/amd64  linux/arm64
docker build --platform linux/%ARCH%  -t "%image_latest%" --build-arg "SP_FILES_DIR=%SP_FILES_DIR%" --secret "id=appsettings,src=%APPSETTINGS%" --secret "id=spini,src=%SPINI%" -f %DOCKERFILE% .


docker run -it -d --name %container% -p 8100:8100  -t %image_latest%

:: optional run
:: by adding a RW docker volume mapped to client path /home/spuser/.aspnet browser cookies will survive across container restarts
:: ---> doesn't matter with api keys only UI logins.
::docker run -it -d --name %container% -p 8100:8100 -v "%our_root%%SP_FILES_DIR%\DockerVolume:/home/spuser/.aspnet" -t %image_latest%


goto fin

:SpDownload
:: for testing we only download once
echo %1 %2
if not exist "%SP_FILES_DIR%\" mkdir "%SP_FILES_DIR%"
pushd "%SP_FILES_DIR%"
if not exist "%2" (
    call "%our_root%sp_downloader.cmd" %SP_DOWNLOAD_KEY% %1 "%2"
)
popd
goto :eof

:fin
popd
endlocal