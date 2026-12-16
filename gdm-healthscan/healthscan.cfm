<!---
  GDM ColdFusion Health Check - server scan file
  ------------------------------------------------
  What it does:   reads version numbers and counts what is in this site's folder.
  What it never does: change files, connect anywhere, read data, passwords or
                  settings, or put code, file names or folder names in its summary.
  How to use:     upload the gdm-healthscan folder (this file and its own small
                  Application.cfc) into the site root, open
                  /gdm-healthscan/healthscan.cfm?key=... once, save the summary file
                  it downloads, then delete the folder. The folder's own
                  Application.cfc keeps the site's login and startup code from
                  running, so the scan works even on sites that need a login.
  Locks:          runs only with its own key, and stops working 48 hours after it
                  was made. Results download as a file and never show on screen.
  License:        PolyForm Noncommercial 1.0.0. (c) GDM Digital Media, gmediagroup.us
  Written in plain tag-based CFML so it runs on Adobe ColdFusion 9 and later,
  Lucee and Railo.
--->
<cfsetting enablecfoutputonly="true" showdebugoutput="false" requesttimeout="300">
<cfset scanKey = "__SCAN_KEY__">
<cfset builtEpoch = "__BUILT_EPOCH__">
<cfset scanRoot = "__SCAN_ROOT__">
<cfset ttlHours = 48>
<cfset maxLines = 500000>
<cfset maxFileBytes = 5242880>
<cfset scanVersion = "0.2.0">

<!--- Offline mode: run from the command line with CommandBox, never through a web server.
      "box execute healthscan.cfm C:\path\to\code" scans that folder on the machine it runs on.
      Only CommandBox's runner creates the $shell variable, so a web request can never switch this on. --->
<cfset offline = structKeyExists(variables, "$shell")>

<!--- 1. Locks: key and expiry (web runs only) --->
<cfif NOT offline>
<cfset nowEpoch = dateDiff("s", createDateTime(1970,1,1,0,0,0), dateConvert("local2utc", now()))>
<cfif NOT isValid("integer", builtEpoch)>
	<cfheader statuscode="403">
	<cfcontent type="text/plain" reset="true"><cfoutput>This copy has not been built yet, so it will not run. Get a ready-to-run copy at https://gmediagroup.us/coldfusion-developer or build one yourself with tools/build_scan (see README.md).</cfoutput>
	<cfabort>
</cfif>
<cfif NOT structKeyExists(url, "key") OR compare(url.key, scanKey) NEQ 0>
	<cfheader statuscode="403">
	<cfcontent type="text/plain" reset="true"><cfoutput>Not authorized.</cfoutput>
	<cfabort>
</cfif>
<cfif nowEpoch - builtEpoch GT ttlHours * 3600 OR nowEpoch LT builtEpoch - 3600>
	<cfheader statuscode="410">
	<cfcontent type="text/plain" reset="true"><cfoutput>This scan file has expired. Please delete the gdm-healthscan folder from the server.</cfoutput>
	<cfabort>
</cfif>
</cfif>

<cfset r = structNew()>
<cfset blocked = arrayNew(1)>
<cfset r["scanVersion"] = scanVersion>
<cfset r["scannedAtUtc"] = dateFormat(dateConvert("local2utc", now()), "yyyy-mm-dd") & "T" & timeFormat(dateConvert("local2utc", now()), "HH:mm:ss") & "Z">

<cfif offline>
	<!--- the engine here is CommandBox's, not the live server's, so server facts are left out --->
	<cfset r["mode"] = "offline">
	<cfset r["engine"] = structNew()>
	<cfset r["java"] = structNew()>
	<cfset r["server"] = structNew()>
<cfelse>
<cfset r["mode"] = "server">
<!--- 2. Engine and version --->
<cfset eng = structNew()>
<cftry>
	<cfif structKeyExists(server, "lucee")>
		<cfset eng["name"] = "Lucee">
		<cfset eng["version"] = server.lucee.version>
	<cfelseif structKeyExists(server, "railo")>
		<cfset eng["name"] = "Railo">
		<cfset eng["version"] = server.railo.version>
	<cfelse>
		<cfset eng["name"] = "Adobe ColdFusion">
		<cfset eng["version"] = server.coldfusion.productversion>
		<cfset eng["edition"] = server.coldfusion.productlevel>
	</cfif>
	<cfcatch><cfset arrayAppend(blocked, "engine")></cfcatch>
</cftry>
<cfset r["engine"] = eng>

<!--- 3. Java --->
<cfset jv = structNew()>
<cftry>
	<cfset sys = createObject("java", "java.lang.System")>
	<cfset jv["version"] = sys.getProperty("java.version")>
	<cfset jv["vendor"] = sys.getProperty("java.vendor")>
	<cfcatch>
		<cftry>
			<cfset jv["version"] = server.java.version>
			<cfset jv["vendor"] = server.java.vendor>
			<cfcatch><cfset arrayAppend(blocked, "java")></cfcatch>
		</cftry>
	</cfcatch>
</cftry>
<cfset r["java"] = jv>

<!--- 4. Web server and OS --->
<cfset sv = structNew()>
<cftry>
	<cfset sv["webServer"] = cgi.server_software>
	<cfset sv["os"] = server.os.name & " " & server.os.version>
	<cfset sv["arch"] = server.os.arch>
	<cfset sv["https"] = cgi.https>
	<cfcatch><cfset arrayAppend(blocked, "server")></cfcatch>
</cftry>
<cftry>
	<cfset sv["appServer"] = getPageContext().getServletContext().getServerInfo()>
	<cfcatch><cfset arrayAppend(blocked, "appServer")></cfcatch>
</cftry>
<cfset r["server"] = sv>
</cfif>

<!--- 5. Code walk --->
<cfset scanDir = getDirectoryFromPath(getCurrentTemplatePath())>
<cfset self = getCurrentTemplatePath()>
<!--- what to scan: offline, the folder given on the command line (or the current folder);
      on a server, the folder set at build time, or else the folder above gdm-healthscan --->
<cfif offline>
	<cfif structKeyExists(variables, "$1")><cfset root = variables["$1"]>
	<cfelseif structKeyExists(variables, "$root")><cfset root = variables["$root"]>
	<cfelse><cfset root = variables["$shell"].pwd()></cfif>
<cfelseif len(scanRoot) AND left(scanRoot, 2) NEQ "__">
	<cfset root = scanRoot>
<cfelse>
	<cfset root = getDirectoryFromPath(left(scanDir, len(scanDir) - 1))>
</cfif>
<cfif NOT listFind("/,\", right(root, 1))><cfset root = root & "/"></cfif>
<cfif NOT directoryExists(root)>
	<cfif NOT offline><cfcontent type="text/plain" reset="true"></cfif>
	<cfoutput>The folder to scan was not found: #root##chr(10)#</cfoutput>
	<cfabort>
</cfif>
<cfset code = structNew()>
<cfset code["files"] = structNew()>
<cfloop list="cfm,cfc,cfml,cfinclude,js" index="ext"><cfset code.files[ext] = 0></cfloop>
<cfset code["lines"] = 0>
<cfset code["folders"] = 0>
<cfset code["skippedLarge"] = 0>
<cfset code["partial"] = false>
<cfset code["applicationCfc"] = 0>
<cfset code["applicationCfm"] = 0>

<cfset risk = structNew()>
<cfloop list="queries,queriesWithUnparamedVars,queriesWithRawUserInput,evaluateCalls,iifCalls,fileUploads,hardcodedQueryPasswords,cfexecute,createObjectJava" index="k"><cfset risk[k] = 0></cfloop>

<cfset adobeTags = "cfpdf,cfpdfform,cfspreadsheet,cfdocument,cfreport,cfchart,cfimage,cfpresentation,cfexchangecalendar,cfexchangeconnection,cfexchangecontact,cfexchangefilter,cfexchangemail,cfexchangetask,cfsharepoint,cfajaxproxy,cfgrid,cfwindow,cflayout,cfmenu,cftooltip,cfpod,cfmap,cfmediaplayer,cfclient,cffileupload,cfprint,cfntauthenticate,cfdiv,cftextarea,cfcalendar,cfslider,cftree">
<cfset lucee = structNew()>
<cfloop list="#adobeTags#" index="t"><cfset lucee[t] = 0></cfloop>
<cfset lucee["dotNetObjects"] = 0>

<cfset fw = structNew()>
<cfloop list="coldbox,fw1,fusebox,machii,modelglue,cfwheels" index="k"><cfset fw[k] = false></cfloop>

<cfset files = "">
<cftry>
	<cfdirectory action="list" directory="#root#" recurse="true" name="files">
	<cfcatch><cfset arrayAppend(blocked, "directoryList")></cfcatch>
</cftry>

<cfif isQuery(files)>
	<cfloop query="files">
		<cfset sep = "/">
		<cfif find("\", files.directory)><cfset sep = "\"></cfif>
		<cfset full = files.directory & sep & files.name>
		<cfset rel = lCase(replace(mid(full, len(root), len(full)), "\", "/", "all"))>
		<cfif reFind("/(gdm-healthscan[^/]*|\.git|\.svn|node_modules|web-inf|cfide|lucee|lucee-server|wwwroot/web-inf)(/|$)", rel)>
			<cfcontinue>
		</cfif>
		<cfset lname = lCase(files.name)>
		<cfif files.type EQ "Dir">
			<cfset code.folders = code.folders + 1>
			<cfif lname EQ "coldbox"><cfset fw.coldbox = true></cfif>
			<cfif lname EQ "machii"><cfset fw.machii = true></cfif>
			<cfif lname EQ "modelglue"><cfset fw.modelglue = true></cfif>
			<cfif lname EQ "wheels"><cfset fw.cfwheels = true></cfif>
			<cfif reFind("^fusebox", lname)><cfset fw.fusebox = true></cfif>
			<cfcontinue>
		</cfif>
		<cfif left(full, len(scanDir)) EQ scanDir><cfcontinue></cfif>
		<cfif lname EQ "one.cfc" AND reFind("/framework/one\.cfc$", rel)><cfset fw.fw1 = true></cfif>
		<cfif lname EQ "coldbox.cfc"><cfset fw.coldbox = true></cfif>
		<cfif lname EQ "application.cfc"><cfset code.applicationCfc = code.applicationCfc + 1></cfif>
		<cfif lname EQ "application.cfm"><cfset code.applicationCfm = code.applicationCfm + 1></cfif>
		<cfset ext = lCase(listLast(lname, "."))>
		<cfif NOT listFind("cfm,cfc,cfml,cfinclude,js", ext)><cfcontinue></cfif>
		<cfset code.files[ext] = code.files[ext] + 1>
		<cfif files.size GT maxFileBytes>
			<cfset code.skippedLarge = code.skippedLarge + 1>
			<cfcontinue>
		</cfif>
		<cfif code.lines GT maxLines>
			<cfset code.partial = true>
			<cfcontinue>
		</cfif>
		<cftry>
			<cffile action="read" file="#full#" variable="src" charset="iso-8859-1">
			<cfcatch><cfset src = ""></cfcatch>
		</cftry>
		<cfif len(src) EQ 0><cfcontinue></cfif>
		<cfset code.lines = code.lines + (len(src) - len(replace(src, chr(10), "", "all"))) + 1>
		<cfif ext EQ "js"><cfcontinue></cfif>

		<!--- queries: found with plain string search so very large files work on every engine --->
		<cfset qpos = 1>
		<cfloop condition="qpos GT 0">
			<cfset qpos = findNoCase("<cfquery", src, qpos)>
			<cfif qpos EQ 0><cfbreak></cfif>
			<cfset nextCh = mid(src, qpos + 8, 1)>
			<cfif NOT reFind("[\s>]", nextCh)><cfset qpos = qpos + 8><cfcontinue></cfif>
			<cfset qend = findNoCase("</cfquery>", src, qpos)>
			<cfif qend EQ 0><cfbreak></cfif>
			<cfset qblock = mid(src, qpos, qend - qpos)>
			<cfset risk.queries = risk.queries + 1>
			<cfset tagEnd = find(">", qblock)>
			<cfset qtag = left(qblock, tagEnd)>
			<cfif reFindNoCase("\bpassword\s*=\s*[""'][^""'##]+[""']", qtag)><cfset risk.hardcodedQueryPasswords = risk.hardcodedQueryPasswords + 1></cfif>
			<cfset body = reReplaceNoCase(mid(qblock, tagEnd + 1, len(qblock)), "<cfqueryparam\b[^>]*>", "", "all")>
			<cfif reFind("##[^##]+##", body)><cfset risk.queriesWithUnparamedVars = risk.queriesWithUnparamedVars + 1></cfif>
			<cfif reFindNoCase("##[^##]*\b(form|url|cookie)\.[^##]*##", body)><cfset risk.queriesWithRawUserInput = risk.queriesWithRawUserInput + 1></cfif>
			<cfset qpos = qend + 10>
		</cfloop>

		<!--- other patterns: scanned in pieces of about 40,000 characters, split at line ends,
		      because some engines return no regex matches on very long strings --->
		<cfset cpos = 1>
		<cfloop condition="cpos LTE len(src)">
			<cfset cend = len(src)>
			<cfif cpos + 40000 LT len(src)>
				<cfset cend = find(chr(10), src, cpos + 40000)>
				<cfif cend EQ 0 OR cend - cpos GT 90000><cfset cend = min(len(src), cpos + 90000)></cfif>
			</cfif>
			<cfset chunk = mid(src, cpos, cend - cpos + 1)>
			<cfset cpos = cend + 1>
			<cfset risk.evaluateCalls = risk.evaluateCalls + arrayLen(reMatchNoCase("\bevaluate\s*\(", chunk))>
			<cfset risk.iifCalls = risk.iifCalls + arrayLen(reMatchNoCase("\biif\s*\(", chunk))>
			<cfset risk.fileUploads = risk.fileUploads + arrayLen(reMatchNoCase("<cffile\b[^>]*action\s*=\s*[""']?upload", chunk))>
			<cfset risk.cfexecute = risk.cfexecute + arrayLen(reMatchNoCase("<cfexecute\b", chunk))>
			<cfset risk.createObjectJava = risk.createObjectJava + arrayLen(reMatchNoCase("createObject\s*\(\s*[""']java[""']", chunk))>
			<!--- Lucee readiness: Adobe-only or extension-needing tags --->
			<cfloop list="#adobeTags#" index="t">
				<cfif findNoCase("<" & t, chunk)>
					<cfset lucee[t] = lucee[t] + arrayLen(reMatchNoCase("<" & t & "\b", chunk))>
				</cfif>
			</cfloop>
			<cfset lucee.dotNetObjects = lucee.dotNetObjects + arrayLen(reMatchNoCase("createObject\s*\(\s*[""']\.net[""']", chunk)) + arrayLen(reMatchNoCase("<cfobject\b[^>]*type\s*=\s*[""']?\.net", chunk))>
		</cfloop>
	</cfloop>
</cfif>

<!--- drop zero counts from the Lucee list to keep the summary short --->
<cfset luceeFound = structNew()>
<cfloop collection="#lucee#" item="k">
	<cfif lucee[k] GT 0><cfset luceeFound[lCase(k)] = lucee[k]></cfif>
</cfloop>

<cfset r["code"] = code>
<cfset r["risk"] = risk>
<cfset r["luceeBlockers"] = luceeFound>
<cfset r["frameworks"] = fw>

<!--- 6. Exposure --->
<cfset ex = structNew()>
<cfset ex["cfideUnderSiteRoot"] = directoryExists(root & "CFIDE")>
<cfset ex["luceeAdminUnderSiteRoot"] = directoryExists(root & "lucee")>
<cfset r["exposure"] = ex>
<cfset r["blocked"] = blocked>

<!--- 7. Deliver: offline, a file in the current folder; on a server, a download, never on screen --->
<cfset json = serializeJSON(r)>
<cfif offline>
	<cfset outFile = variables["$shell"].pwd()>
	<cfif NOT listFind("/,\", right(outFile, 1))><cfset outFile = outFile & "/"></cfif>
	<cfset outFile = outFile & "healthscan-summary.json">
	<cffile action="write" file="#outFile#" output="#json#">
	<cfoutput>Scanned #root##chr(10)#Summary saved to #outFile##chr(10)#Open it to see exactly what it holds before sending it.#chr(10)#</cfoutput>
	<cfabort>
</cfif>
<cfheader name="Content-Disposition" value="attachment; filename=healthscan-summary.json">
<cfheader name="Cache-Control" value="no-store">
<cfcontent type="application/json; charset=utf-8" reset="true"><cfoutput>#json#</cfoutput>

<!--- 8. Try to remove this folder --->
<cftry>
	<cffile action="delete" file="#self#">
	<cffile action="delete" file="#scanDir#Application.cfc">
	<cfif fileExists(scanDir & "index.cfm")><cffile action="delete" file="#scanDir#index.cfm"></cfif>
	<cfdirectory action="delete" directory="#scanDir#">
	<cfcatch></cfcatch>
</cftry>
