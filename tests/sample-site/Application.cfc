<cfcomponent>
  <cfset this.name = "sampleapp">
  <cfset this.ormEnabled = true>
  <cfset this.mappings["/lib"] = expandPath("./lib")>
  <cffunction name="onRequestStart"><cfargument name="page"><cfoutput>LOGIN REQUIRED</cfoutput><cfabort></cffunction>
</cfcomponent>
