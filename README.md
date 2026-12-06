# ExampleCloudBuild

## StreetPerfect cloud build example

This is a working AWS code pipeline example that builds a working SP web app container.

Files in this repo:

- **aws_codebuild_sample.yml**\
The cloud build YAML script (AWS codebuild flavour)

- **sp_downloader.sh**\
The SP downloader script. This implements our download api and validates the integrity of each download. This can be used in any environment.

- **StreetPerfect.dockerfile**\
The dockerfile that builds the SP web api container.

- **sp_downloader.cmd**\
The Windows batch version of the downloader script.\
Usage: sp_downloader.cmd [download key] [file id] [output filename]

- **sp_downloader.py**\
The Python version of the downloader script. The Python downloder is written as a class and can be easily imported into other scripts or can be called with parameters like the shell scripts.

- **_Docker_Test_Build.cmd**\
You can test the Docker build locally by installing Docker Desktop and running this batch file. The StreetPerfect web api can then be accessed locally by opening http://localhost:8100


### Pros of running a container

- Building the container each month (after the monthly DB is released) will provide you an easy way update the database.
- Building each month also ensures all patches/updates are inherently applied.
- There is no downtime since containers are deployed in "rolling" fashion (new container must be running before the old one is turned off)
- You can easily load share multiple container instances and/or have new instances created on demand.
- You can run two containers in two different cloud zones (ie different computer rooms) allowing for both high availability and load sharing.
- That said, nothing stopping you from running SP on a (Windows or Linux) server instance and setting the SP webapi to download the new DB itself each month.



### How this cloud YAML build works: 

Every cloud platform (that I know of) has a CI/CD (Continuous Integration and Continuous Deployment) based on the YAML file format.
In our example we use AWS CodePipeline.

AWS CodePipeline looks at your GitHub StreetPerfect webapi repository (basically a clone/fork of this repo you'll need to make) and when it sees a change it will trigger a build.  You can also manually trigger a build OR have an AWS EventBridge event trigger it automatically each month.

The build runs the YAML file which downloads the latest SP software and data and calls docker to build the container image.
The image is then pushed to an AWS Container Repository and then deploys the new image to your cluster.

The YAML file makes use of the AWS Secrets Manager to provide the settings files and the Download Key to the script.

**appsettings.Production.json**\
This file contains the production settings for the webapi application.

**StreetPerfectAddressAccuracy.Ini**\
This file contains the configuration for the internal SP Server.

