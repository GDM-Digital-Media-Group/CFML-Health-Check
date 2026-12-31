<!--- Planted Adobe-only patterns for the Lucee scan test. Not real code. --->
<cfhtmltopdf destination="x.pdf"><p>hi</p></cfhtmltopdf>
<cfoauth type="google" clientid="x" result="r">
<cfset s = spreadsheetNew("x")>
<cfset spreadsheetAddRow(s, "a,b")>
<cfset u = entityLoad("User")>
<cfset ormFlush()>
<cfset restInitApplication(expandPath("."), "api")>
<cfset clean = getSafeHTML(form.x)>
<cfset sf = createObject("java", "coldfusion.server.ServiceFactory")>
<cfif server.coldfusion.productversion GT 11></cfif>
<cfset j = serializeJSON({a=1})>
<cfquery name="q2" dbtype="query">select * from q</cfquery>
<cfform name="f"><cfinput name="d" type="datefield"></cfform>
