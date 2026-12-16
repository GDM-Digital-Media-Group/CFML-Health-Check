<cffile action="upload" filefield="f" destination="#expandPath('.')#">
<cfpdf action="merge" destination="out.pdf"></cfpdf>
<cfdocument format="pdf">hi</cfdocument>
<cfset n = createObject(".net", "System.Text.StringBuilder")>
<cfset j = createObject("java", "java.lang.System")>
