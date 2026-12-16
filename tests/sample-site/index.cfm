<cfquery name="q" datasource="dsn" username="sa" password="example">
  SELECT * FROM users WHERE id = #url.id#
</cfquery>
<cfquery name="q2" datasource="dsn">
  SELECT * FROM users WHERE id = <cfqueryparam value="#url.id#" cfsqltype="cf_sql_integer">
</cfquery>
<cfset x = evaluate("1+1")>
<cfoutput>#iif(true, de("a"), de("b"))#</cfoutput>
<cfgrid name="g" query="q"></cfgrid>
