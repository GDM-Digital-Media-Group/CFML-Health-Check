<cfcomponent>
  <cfset this.name = "sampleapp">
  <cffunction name="onRequestStart"><cfargument name="page"><cfoutput>LOGIN REQUIRED</cfoutput><cfabort></cffunction>
</cfcomponent>
