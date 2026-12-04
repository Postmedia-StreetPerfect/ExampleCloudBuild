# this dockerfile builds the StreetPerfect api server

FROM mcr.microsoft.com/dotnet/aspnet:11.0-resolute AS base

# ASPNETCORE_URLS is used by the webapi to specifiy the HTTP port to listen on - currently 8100
ENV ASPNETCORE_URLS=http://+:8100
EXPOSE 8100

# only requirement for SP server is libzip, for Ubuntu (24.04 LTS) this is the libzip4 package
# I alweays run upgrade, it's up to you
# for noble
#RUN apt-get update && apt-get upgrade -y && apt-get install -y libgssapi-krb5-2 curl libzip4

# FOR resolute, libterm-readline-gnu-perl prevents some whatever apt error
RUN apt-get update && apt-get upgrade -y && apt-get install -y libzip5 libterm-readline-gnu-perl

# BUILD layer
FROM base AS build
WORKDIR /app
 
# copy in the streetperfect linux server software (must be the correct arch! x64 or arm64)
COPY streetperfect.tar.gz .

# extract to . - will create a StreetPerfect folder from tar extraction
#this fails on AWS 
#RUN tar -xvzf streetperfect.tar.gz

# minimal copy
COPY StreetPerfect/AddressAccuracy/BatchDriverFiles StreetPerfect/AddressAccuracy/BatchDriverFiles/
COPY StreetPerfect/AddressAccuracy/DatabaseFiles StreetPerfect/AddressAccuracy/DatabaseFiles/
COPY StreetPerfect/AddressAccuracy/ServerFiles StreetPerfect/AddressAccuracy/ServerFiles/
COPY StreetPerfect/AddressAccuracy/SharedFiles StreetPerfect/AddressAccuracy/SharedFiles/
COPY StreetPerfect/WebApi/StreetPerfectWebApi StreetPerfect/WebApi/StreetPerfectWebApi/

# copy in the latest database and index files
WORKDIR /app/StreetPerfect/AddressAccuracy/DatabaseFiles/Canadian
COPY StreetPerfect_Std.dbz .
COPY StreetPerfect_Std.indz .

# copy over YOUR config files from the secrets mount
WORKDIR /app/StreetPerfect/WebApi/StreetPerfectWebApi
RUN --mount=type=secret,id=appsettings cp /run/secrets/appsettings appsettings.Production.json && chmod 444 appsettings.Production.json

WORKDIR /app/StreetPerfect/AddressAccuracy/ServerFiles
RUN --mount=type=secret,id=spini cp /run/secrets/spini StreetPerfectAddressAccuracy.Ini && chmod 444 StreetPerfectAddressAccuracy.Ini


# FINAL layer (from base!)
FROM base AS final
# create a non-root user to run the webapi
RUN useradd -m spuser

# grab the whole StreetPerfect folder from the build layer 
COPY --from=build --chown=spuser:spuser  /app/StreetPerfect /opt/StreetPerfect
WORKDIR /opt/StreetPerfect
RUN ls -Rl

WORKDIR /opt/StreetPerfect/WebApi/StreetPerfectWebApi

# switch to the non-root user
USER spuser
ENTRYPOINT ["dotnet", "StreetPerfectWebApi.dll"]

