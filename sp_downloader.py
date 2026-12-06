import sys, os, logging, hashlib, json
import  requests, argparse

logger = logging.getLogger("SpDownloader")
logging.basicConfig(level=logging.INFO)

ScriptDesc = "StreetPerfect File downloader"

# globally set to False if you are getting SSL errors (caused by your firewall packet inspection)
g_VERIFY_SSL = True

test_args = [] # ['', 'prerelease-server-lin-x64', '-apikey', 'faw6dw16y1hf5ygq0gka4p5lilmlxjhpvcxac1tptpha156rtxq'] #, '-finfo', '-out', 'streetperfect.tar.gz']

def main(_args):
    parser = argparse.ArgumentParser(prog=os.path.basename(_args[0]), description=f'{ScriptDesc}, by Bill Miller, StreetPerfect Dec 2026')
    parser.add_argument('fileId', help='A required StreetPerfect download api file id (ex. std-db or server-lin-x64)')
    parser.add_argument('-apikey',  help='StreetPerfect.com download key')
    parser.add_argument('-out',  help='An optional output filename')
    parser.add_argument('-ssl_no_verify', action='store_true', help='Optionally ignore SSL handshake errors')
    parser.add_argument('-finfo', action='store_true', help='Save the download api info to out, ignores fileid can use without apiKey')
    args = parser.parse_args(_args[1:])

    client = SpDownloader(download_key=args.apikey, verify_ssl=not args.ssl_no_verify)
    if args.finfo:
        client.SaveFilesInfo(out_filename=args.out)
    else:
        client.Download(file_key=args.fileId, out_filename=args.out)

    # note we could script downloading all files required in one shot
    #client.Download(file_key="prerelease-server-lin-x64", out_filename="streetperfect.tar.gz")
    #client.Download(file_key="std-db", out_filename="StreetPerfect_Std.dbz")
    #client.Download(file_key="std-ind", out_filename="StreetPerfect_Std.indz")



class SpDownloader:
    HOST= 'https://api.streetperfect.com'
    # for testing
    #HOST= 'http://localhost:8000'

    def __init__(self, download_key=None, verify_ssl=g_VERIFY_SSL):
        self.download_key = download_key
        self.verify_ssl = verify_ssl
        self.spFileInfo = None

    def _getFilesInfo(self, force=False):
        if not self.spFileInfo or force:
            # fetch all the file info from the download api
            logger.info("Fetching SP file info from api")
            resp = requests.get(f"{self.HOST}/api/Download", headers={'accept': 'application/json', "X-Api-Key": self.download_key}, verify=self.verify_ssl)
            resp.raise_for_status()
            self.spFileInfo = resp.json()

            if not self.spFileInfo:
                logger.error("error downloading SP file info (nothing returned)")
                raise Exception("No SP file info found")
    
    def SaveFilesInfo(self, out_filename=None):
        self._getFilesInfo()
        jstr = json.dumps(self.spFileInfo, indent=4, sort_keys=True)
        if out_filename:
            logger.info("Writing api files info to %s", out_filename)
            with open(out_filename, "w") as f:
                f.write(jstr)
        else:
            print(jstr)

    def Download(self, file_key=None, out_filename=None):

        self._getFilesInfo()
        dbInfo = self.spFileInfo.get(file_key, {})

        if not dbInfo or not all(k in dbInfo for k in ['hash', 'filename', 'available', 'hashType']) :
            msg = f"Missing key file information for '{file_key}' file key "
            logger.error(msg)
            raise Exception(msg)
        
        sp_file_hash = dbInfo['hash']
        sp_filename = dbInfo['filename']
        file_available = dbInfo['available']
        file_hashType = dbInfo['hashType']

        if not sp_file_hash or not sp_filename or not file_available:
            msg = f"Blank key file information for '{file_key}' file key "
            logger.error(msg)
            raise Exception(msg)

        url = f"{self.HOST}/api/Download/{file_key}"
        try:
            hash_func = hashlib.new(file_hashType)
        except ValueError:
            logger.error("error creating hash func '%s', falling back to %s", file_hashType, 'sha256')
            hash_func = hashlib.new('sha256')

        out_filename = out_filename if out_filename else sp_filename
        if os.path.exists(out_filename):
            os.remove(out_filename)

        logger.info("Downloading %s from %s to %s", sp_filename, self.HOST, out_filename)

        with requests.get(url, headers={"X-Api-Key": self.download_key}, stream=True, verify=self.verify_ssl) as response:
            response.raise_for_status()
            with open(out_filename, 'wb') as f:
                for chunk in response.iter_content(chunk_size=1024*1024):
                    if chunk: 
                        f.write(chunk)
                        hash_func.update(chunk)

        file_hash = hash_func.hexdigest()
        file_size = os.path.getsize(out_filename)

        if file_hash != sp_file_hash:
            err = f"Hash mismatch! Expected: {sp_file_hash}, Got: {file_hash}"
            logger.error(err)
            #os.remove(out_filename) we'll leave it
            raise Exception(err)
        else:
            logger.info("Hash for %s OK!", out_filename)

        logger.info("Download completed and validated. File size: %d bytes", file_size)

if __name__ == "__main__":
    main(test_args if test_args else sys.argv)

