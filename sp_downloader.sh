#!/bin/bash

# StreetPerfect Download API Script, Dec 2026
# This script downloads the latest StreetPerfect database files and software from the StreetPerfect.com download API. 
#
# First parameter is your StreetPerfect.com download key - generated on the StreetPerfect.com support page
#
# Second parameter is the file key to download (std-db, poc-db, std-ind, server-lin-x64, server-lin-arm64)
# downlaod file key (for all possible keeys see https://api.streetperfect.com/api/download/ )
# std-db             - the standard Canadian database file (api correction)
# poc-db             - the point-of-call Canadian database file (batch only)
# std-ind            - the standard Canadian index file (typeahead)
# server-lin-x64     - the Linux x64 (Intel) server software
# server-lin-arm64   - the Linux arm64 server software
#
# Third parameter is the output filename (optional) - if not specified, the filename from the API will be used
#

# these are set from parameters
SP_DOWNLOAD_KEY=
SP_FILE_KEY="std-db"
SP_OUT_FILENAME=


# add --ssl-no-revoke to the curl opts if you are getting SSL errors (usually caused by YOUR firewall packet inspection)
CURL_OPTS="--no-progress-meter --create-dirs"

# terminate script if bad hash found - always checks hashes even if No
CHECK_HASHES="Yes"

# only for testing
SP_FILE_INFO_JSON="spfileinfo.json"
HOST="https://api.streetperfect.com"
#HOST="http://192.168.1.20:8000"


delete_file_if_older_than() {
    local file="$1"
    local minutes="$2"
    if [[ -n $(find "$file" -maxdepth 0 -mmin "-$minutes" 2>/dev/null) ]]; then
        echo "$file exists and is less than $minutes minutes old."
    else
        echo "$file does not exist or is older than $minutes minutes. Deleting..."
        rm -f "$file"
    fi
}

check_hash(){
    local expected_hash="$1"
    local file_to_check="$2"
    if echo "$expected_hash  $file_to_check" | sha256sum --check --status; then
        echo "Hash for $file_to_check matches OK!"
    else
        if [[ $CHECK_HASHES == "Yes" ]]; then
            echo "Hash mismatch for $file_to_check! Expected $expected_hash, exiting."
            exit 1
        else
            echo "Hash mismatch for $file_to_check! Expected $expected_hash, NOT exiting since CHECK_HASHES is NOT Yes."
        fi
    fi
}

# SP web account download key - parameter 1
if [[ -n "$1" ]]; then
    SP_DOWNLOAD_KEY=$1
fi

if [[ -z "$SP_DOWNLOAD_KEY" ]]; then
    echo "Your SP Download Key is required. Please provide a valid key as the first parameter."
    exit 1
fi


# download file key - parameter 2 (std-db, poc-db, std-ind, server-lin-x64, server-lin-arm64)
if [[ -n "$2" ]]; then
    SP_FILE_KEY=$2
fi

# output filename - parameter 3
if [[ -n "$3" ]]; then
    SP_OUT_FILENAME=$3
fi


#delete_file_if_older_than "$SP_FILE_INFO_JSON" 60
rm -f "$SP_FILE_INFO_JSON"

# check if our file info json exists
if [[ ! -s "$SP_FILE_INFO_JSON" ]]; then
    # get the downlaod api file info, this contains the expected hashes for all downloads
    # note that by using the download key an 'available' = true/false field is added
    curl $CURL_OPTS -fs -w "%{onerror}Error (%{exitcode}): %{errormsg}\n" "$HOST/api/download/" -H "X-Api-Key: $SP_DOWNLOAD_KEY" --output "$SP_FILE_INFO_JSON"

    if [ ! -f "$SP_FILE_INFO_JSON" ]; then
        echo "Failed to download SP File Info from $HOST/api/download/"
        exit 1
    fi
fi

# grab the file hash from the file info json - requires jq
sp_file_hash=$(jq -r ".[\"$SP_FILE_KEY\"].hash" "$SP_FILE_INFO_JSON")
sp_filename=$(jq -r ".[\"$SP_FILE_KEY\"].filename" "$SP_FILE_INFO_JSON")
file_available=$(jq -r ".[\"$SP_FILE_KEY\"].available" "$SP_FILE_INFO_JSON")

if [[ -z "$sp_file_hash"  || "$sp_file_hash" == "null" ]]; then
    echo "Failed to retrieve hash for file key (bad key?): $SP_FILE_KEY"
    exit 1
fi

if [[ -n "$file_available" && "$file_available" != "null" && "$file_available" != "true" ]]; then
    echo "Warning: File shows as not available for download (contact support if this is not expected): $SP_FILE_KEY"
fi

if [[ -z "$SP_OUT_FILENAME" ]]; then
    SP_OUT_FILENAME="$sp_filename"
fi

rm -f "$SP_OUT_FILENAME"

echo "Downloading $sp_filename from $HOST to $SP_OUT_FILENAME"

curl $CURL_OPTS -fs -w "%{onerror}Error (%{exitcode}): %{errormsg}\n" "$HOST/api/Download/$SP_FILE_KEY" -H "X-Api-Key: $SP_DOWNLOAD_KEY" --output $SP_OUT_FILENAME

if [[ ! -s "$SP_OUT_FILENAME" ]]; then
    echo "Failed to download file: $SP_OUT_FILENAME"
    exit 1
fi

check_hash "$sp_file_hash" "$SP_OUT_FILENAME"

exit 0



