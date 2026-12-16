<!---
  GDM ColdFusion Health Check. This tiny Application.cfc keeps the site's own
  Application.cfc (logins, redirects, startup code) from running for the scan.
  It turns off sessions and client storage and does nothing else.
--->
<cfcomponent output="false">
	<cfset this.name = "gdmHealthScan">
	<cfset this.sessionManagement = false>
	<cfset this.clientManagement = false>
	<cfset this.setClientCookies = false>
</cfcomponent>
