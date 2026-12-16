<!---
  GDM ColdFusion Health Check. A blank default page, so opening the folder itself
  shows nothing and never lists its files. It returns "Not found".
--->
<cfsetting enablecfoutputonly="true" showdebugoutput="false">
<cfheader statuscode="404">
<cfcontent type="text/plain" reset="true"><cfoutput>Not found.</cfoutput>
