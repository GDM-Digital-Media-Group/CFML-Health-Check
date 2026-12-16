<!---
  GDM ColdFusion Health Check - server scan file
  ------------------------------------------------
  What it does:   reads version numbers and counts what is in a code folder.
  What it never does: change the site's files, connect anywhere, read data,
                  passwords or settings, or put code, file names or folder names
                  in its summary.
  How to use:     see README.md. Offline: "box execute healthscan.cfm C:\path\to\code"
                  on any machine with a copy of the code. On a server: put the
                  gdm-healthscan folder anywhere the engine runs it (the built-in
                  port 8500/8888 site, a throwaway local-only site, or near the
                  code) and open healthscan.cfm?key=... in a browser. The folder's
                  own Application.cfc keeps the site's login and startup code from
                  running.
  On a server:    the page shows live progress, and every error and warning in
                  plain text. The scan runs in short steps; the counts so far are
                  kept in the server's memory (never on disk), so after an error
                  or a time-out "Retry" carries on where it stopped. When it is
                  done you download the summary, then press "Delete the scan
                  folder". Nothing is deleted before you say so.
  Locks:          runs only with its own key, and stops working 48 hours after it
                  was made. The summary is only ever sent as a download.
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
<cfset scanVersion = "0.3.2">
<!--- seconds of work per step on a server; each step reports progress to the page --->
<cfset stepSeconds = 5>

<!--- Offline mode: run from the command line with CommandBox, never through a web server.
      "box execute healthscan.cfm C:\path\to\code" scans that folder on the machine it runs on.
      Only CommandBox's runner creates the $shell variable, so a web request can never switch this on. --->
<cfset offline = structKeyExists(variables, "$shell")>

<!--- 1. Locks: key and expiry (web runs only) --->
<cfif NOT offline>
<!--- seconds since 1970 in UTC, straight from the server clock. getTickCount() is milliseconds
      since 1970 UTC on every engine, so the server's time zone never matters. (Date arithmetic with
      dateConvert gave answers 5+ hours off on Adobe ColdFusion 2025 in non-UTC zones.) --->
<cfset nowEpoch = int(getTickCount() / 1000)>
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

<!--- 2. What to scan: offline, the folder given on the command line (or the current folder);
      on a server, the folder set at build time, or else the folder above gdm-healthscan --->
<cfset scanDir = getDirectoryFromPath(getCurrentTemplatePath())>
<cfset self = getCurrentTemplatePath()>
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

<cfset action = "page">
<cfif offline><cfset action = "step">
<cfelseif structKeyExists(url, "do") AND listFindNoCase("step,get,finish,restart", url.do)><cfset action = lCase(url.do)></cfif>
<cfset stateKey = "scan_" & hash(scanKey & "|" & root)>

<!--- 3. The progress page (no results on it; it calls the steps below) --->
<cfif action EQ "page">
<cfset rootExists = directoryExists(root)>
<!--- plain replace instead of htmlEditFormat, which newer engines dropped --->
<cfset rootHtml = replace(replace(replace(replace(root, "&", "&amp;", "all"), "<", "&lt;", "all"), ">", "&gt;", "all"), """", "&quot;", "all")>
<cfcontent type="text/html; charset=utf-8" reset="true"><cfoutput><!DOCTYPE html>
<html lang="en"><head><meta charset="utf-8"><meta name="robots" content="noindex,nofollow">
<title>ColdFusion Health Check scan</title>
<style>
body{font:16px/1.5 system-ui,-apple-system,"Segoe UI",Arial,sans-serif;max-width:720px;margin:40px auto;padding:0 20px;color:##111}
h1{font-size:22px;margin:0 0 4px}.sub{color:##555;margin:0 0 24px}
.bar{height:18px;background:##e5e5e5;border-radius:3px;overflow:hidden}.fill{height:100%;width:0;background:##111;transition:width .3s}
##status{margin:12px 0;font-weight:600}.box{border:1px solid ##ccc;border-left:4px solid ##d4a000;padding:10px 14px;margin:14px 0;white-space:pre-wrap;word-break:break-word}
.err{border-left-color:##c00}.ok{border-left-color:##090}button,a.btn{font:inherit;padding:8px 16px;margin:6px 8px 0 0;border:1px solid ##111;background:##111;color:##fff;border-radius:3px;cursor:pointer;text-decoration:none;display:inline-block}
button.alt{background:##fff;color:##111}.hide{display:none!important}code{background:##f2f2f2;padding:1px 4px}
</style></head><body>
<h1>ColdFusion Health Check scan</h1>
<p class="sub">Scanning <code>#rootHtml#</code>. Code, file names and folder names never go into the summary.</p>
<div class="bar"><div class="fill" id="fill"></div></div>
<div id="status">Starting...</div>
<div id="warn" class="box hide"></div>
<div id="err" class="box err hide"></div>
<div id="actions">
<button id="retry" class="hide">Retry</button>
<a id="get" class="btn hide" href="?key=#urlEncodedFormat(scanKey)#&amp;do=get">Download summary</a>
<button id="finish" class="alt hide">Delete the scan folder</button>
<button id="restart" class="alt hide">Start over</button>
</div>
<div id="done" class="box ok hide"></div>
<script>
(function(){
var base="?key=#urlEncodedFormat(scanKey)#";
function $(i){return document.getElementById(i);}
function show(i,on){$(i).className=$(i).className.replace(/ ?hide/g,"")+(on?"":" hide");}
function call(what,cb){
	var x=new XMLHttpRequest();
	x.open("GET",base+"&do="+what+"&t="+new Date().getTime(),true);
	x.onreadystatechange=function(){
		if(x.readyState!==4)return;
		var d=null;try{d=JSON.parse(x.responseText);}catch(e){}
		cb(x.status,d,x.responseText);
	};
	x.send();
}
function warnings(list){
	if(list&&list.length){$("warn").textContent="Warnings:\n- "+list.join("\n- ");show("warn",true);}
	else show("warn",false);
}
function step(){
	show("retry",false);show("err",false);
	call("step",function(code,d,raw){
		if(!d){
			$("err").textContent="The server answered with HTTP "+code+" instead of progress. Press Retry to carry on where it stopped.\n\n"+(raw||"(no response)").replace(/<[^>]*>/g," ").replace(/\s+\n/g,"\n").substring(0,4000);
			show("err",true);show("retry",true);show("restart",true);$("status").textContent="Stopped.";return;
		}
		var pct=d.total?Math.floor(100*d.done/d.total):100;
		$("fill").style.width=pct+"%";
		$("status").textContent=d.message;
		warnings(d.warnings);
		if(d.status==="running"){setTimeout(step,100);}
		else if(d.status==="error"){$("err").textContent=d.error;show("err",true);show("retry",true);show("restart",true);}
		else if(d.status==="done"){show("get",true);show("finish",true);show("restart",true);}
	});
}
$("retry").onclick=step;
$("restart").onclick=function(){call("restart",function(){$("fill").style.width="0";show("get",false);show("finish",false);show("restart",false);step();});};
var upload="https://gmediagroup.us/coldfusion-developer/results?key=#urlEncodedFormat(scanKey)#";
$("get").onclick=function(){$("done").innerHTML="Your browser should now save healthscan-summary.json. Open it to see exactly what it holds. Then upload it at <a href=\""+upload+"\" target=\"_blank\" rel=\"noopener\">gmediagroup.us/coldfusion-developer/results</a> for your free readiness report, and press \"Delete the scan folder\".";show("done",true);};
$("finish").onclick=function(){
	if(!window.confirm("Delete the scan folder from this server now?"))return;
	call("finish",function(code,d,raw){
		if(d&&d.status==="deleted"){$("done").textContent=d.message;show("done",true);show("get",false);show("finish",false);show("restart",false);}
		else{$("err").textContent=(d&&d.error)?d.error:("HTTP "+code+": "+(raw||"").substring(0,2000));show("err",true);}
	});
};
<cfif rootExists>step();<cfelse>$("status").textContent="Stopped.";$("err").textContent="The folder to scan was not found: #jsStringFormat(root)#\nRebuild the scan with --root set to the code folder.";show("err",true);</cfif>
})();
</script>
</body></html></cfoutput>
<cfabort>
</cfif>

<!--- 4. Small actions: download the finished summary, delete the folder, start over --->
<cfif action EQ "get">
	<cfset summary = "">
	<cflock scope="application" type="readonly" timeout="10">
		<cfif structKeyExists(application, stateKey) AND structKeyExists(application[stateKey], "summary")><cfset summary = application[stateKey].summary></cfif>
	</cflock>
	<cfif NOT len(summary)>
		<cfheader statuscode="409">
		<cfcontent type="text/plain" reset="true"><cfoutput>There is no finished scan to download yet. Open this page without "&do=get" to run it.</cfoutput>
		<cfabort>
	</cfif>
	<cfheader name="Content-Disposition" value="attachment; filename=healthscan-summary.json">
	<cfheader name="Cache-Control" value="no-store">
	<cfcontent type="application/json; charset=utf-8" reset="true"><cfoutput>#summary#</cfoutput>
	<cfabort>
</cfif>

<cfif action EQ "restart">
	<cflock scope="application" type="exclusive" timeout="10"><cfset structDelete(application, stateKey)></cflock>
	<cfset out = structNew()><cfset out["status"] = "restarted">
	<cfcontent type="application/json; charset=utf-8" reset="true"><cfoutput>#serializeJSON(out)#</cfoutput>
	<cfabort>
</cfif>

<cfif action EQ "finish">
	<cfset out = structNew()>
	<cflock scope="application" type="exclusive" timeout="10"><cfset structDelete(application, stateKey)></cflock>
	<cftry>
		<!--- the scan file goes first, so it can never be left behind without its own Application.cfc --->
		<cffile action="delete" file="#self#">
		<cfif fileExists(scanDir & "Application.cfc")><cffile action="delete" file="#scanDir#Application.cfc"></cfif>
		<cfif fileExists(scanDir & "index.cfm")><cffile action="delete" file="#scanDir#index.cfm"></cfif>
		<cfdirectory action="delete" directory="#scanDir#">
		<cfset out["status"] = "deleted">
		<cfset out["message"] = "The scan folder has been deleted from this server. You can close this page.">
		<cfcatch>
			<cfset out["status"] = "error">
			<cfset out["error"] = "The scan folder could not be deleted: " & cfcatch.message & " " & cfcatch.detail & chr(10) & "Please delete this folder by hand: " & scanDir & chr(10) & "It stops working 48 hours after it was built either way.">
		</cfcatch>
	</cftry>
	<cfcontent type="application/json; charset=utf-8" reset="true"><cfoutput>#serializeJSON(out)#</cfoutput>
	<cfabort>
</cfif>

<!--- 5. One step of the scan. On a server each step works for a few seconds and keeps
      its counts in this folder's own application memory, so the page can show progress
      and a step that fails can be retried without starting over. Offline it runs to the end. --->
<cfset startTick = getTickCount()>
<cfif structKeyExists(url, "seconds") AND isValid("integer", url.seconds) AND url.seconds GTE 1 AND url.seconds LT stepSeconds>
	<cfset stepSeconds = url.seconds>
</cfif>
<cfset state = structNew()>
<cfif NOT offline>
	<cflock scope="application" type="readonly" timeout="10">
		<cfif structKeyExists(application, stateKey)><cfset state = application[stateKey]></cfif>
	</cflock>
</cfif>

<cfif NOT structKeyExists(state, "pos")>
	<cfif NOT directoryExists(root)>
		<cfset out = structNew()>
		<cfset out["status"] = "error"><cfset out["done"] = 0><cfset out["total"] = 0>
		<cfset out["message"] = "Stopped.">
		<cfset out["error"] = "The folder to scan was not found: " & root>
		<cfset out["warnings"] = arrayNew(1)>
		<cfif offline><cfoutput>#out.error##chr(10)#</cfoutput><cfelse><cfcontent type="application/json; charset=utf-8" reset="true"><cfoutput>#serializeJSON(out)#</cfoutput></cfif>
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
	<cfset code["unreadable"] = 0>
	<cfset code["skippedAfterError"] = 0>

	<cfset risk = structNew()>
	<cfloop list="queries,queriesWithUnparamedVars,queriesWithRawUserInput,evaluateCalls,iifCalls,fileUploads,hardcodedQueryPasswords,cfexecute,createObjectJava" index="k"><cfset risk[k] = 0></cfloop>

	<cfset lucee = structNew()>
	<cfloop list="cfpdf,cfpdfform,cfspreadsheet,cfdocument,cfreport,cfchart,cfimage,cfpresentation,cfexchangecalendar,cfexchangeconnection,cfexchangecontact,cfexchangefilter,cfexchangemail,cfexchangetask,cfsharepoint,cfajaxproxy,cfgrid,cfwindow,cflayout,cfmenu,cftooltip,cfpod,cfmap,cfmediaplayer,cfclient,cffileupload,cfprint,cfntauthenticate,cfdiv,cftextarea,cfcalendar,cfslider,cftree" index="t"><cfset lucee[t] = 0></cfloop>
	<cfset lucee["dotNetObjects"] = 0>

	<cfset fw = structNew()>
	<cfloop list="coldbox,fw1,fusebox,machii,modelglue,cfwheels,taffy" index="k"><cfset fw[k] = false></cfloop>

	<!--- list the files, trying twice in case the disk or share is briefly busy --->
	<cfset files = "">
	<cfset listError = "">
	<cfloop from="1" to="2" index="attempt">
		<cftry>
			<cfdirectory action="list" directory="#root#" recurse="true" name="files">
			<cfbreak>
			<cfcatch>
				<cfset files = "">
				<cfif attempt EQ 2><cfset listError = cfcatch.message & " " & cfcatch.detail><cfelse><cfset sleep(1000)></cfif>
			</cfcatch>
		</cftry>
	</cfloop>
	<cfif NOT isQuery(files)><cfset files = queryNew("directory,name,type,size")></cfif>
	<cfset state["files"] = files>
	<cfset state["pos"] = 1>
	<cfset state["steps"] = 0>
	<cfset state["listError"] = listError>
	<cfset state["lastError"] = "">
	<cfset state["code"] = code>
	<cfset state["risk"] = risk>
	<cfset state["lucee"] = lucee>
	<cfset state["fw"] = fw>
	<cfif NOT offline>
		<cflock scope="application" type="exclusive" timeout="10"><cfset application[stateKey] = state></cflock>
	</cfif>
</cfif>

<!--- one step at a time: a second tab or a double click waits instead of scanning twice --->
<cfif NOT offline AND structKeyExists(state, "busyUntil") AND state.busyUntil GT getTickCount()>
	<cfset out = structNew()>
	<cfset out["status"] = "running">
	<cfset out["done"] = min(state.pos - 1, state.files.recordCount)>
	<cfset out["total"] = state.files.recordCount>
	<cfset out["warnings"] = arrayNew(1)>
	<cfset out["message"] = "Another step is already running (is this page open twice?). Waiting...">
	<cfset sleep(1000)>
	<cfcontent type="application/json; charset=utf-8" reset="true"><cfoutput>#serializeJSON(out)#</cfoutput>
	<cfabort>
</cfif>
<cfset state["busyUntil"] = getTickCount() + (stepSeconds + 20) * 1000>
<cfset state.steps = state.steps + 1>
<cfset files = state.files>
<cfset code = state.code>
<cfset risk = state.risk>
<cfset lucee = state.lucee>
<cfset fw = state.fw>
<cfset adobeTags = "cfpdf,cfpdfform,cfspreadsheet,cfdocument,cfreport,cfchart,cfimage,cfpresentation,cfexchangecalendar,cfexchangeconnection,cfexchangecontact,cfexchangefilter,cfexchangemail,cfexchangetask,cfsharepoint,cfajaxproxy,cfgrid,cfwindow,cflayout,cfmenu,cftooltip,cfpod,cfmap,cfmediaplayer,cfclient,cffileupload,cfprint,cfntauthenticate,cfdiv,cftextarea,cfcalendar,cfslider,cftree">
<cfset paused = false>
<cfset failed = false>
<cfset failMsg = "">
<!--- an item that was being read when the last step died is skipped this time --->
<cfif structKeyExists(state, "inItem") AND state.inItem>
	<cfset code.skippedAfterError = code.skippedAfterError + 1>
	<cfset state.inItem = false>
</cfif>

<cftry>
<cfif state.pos LTE files.recordCount>
	<cfloop from="#state.pos#" to="#files.recordCount#" index="i">
		<cfif NOT offline AND getTickCount() - startTick GT stepSeconds * 1000>
			<cfset paused = true>
			<cfset state.inItem = false>
			<cfbreak>
		</cfif>
		<cfif offline AND i MOD 500 EQ 0>
			<cftry><cfset variables["$shell"].printString("  " & i & " of " & files.recordCount & " items" & chr(10))><cfcatch></cfcatch></cftry>
		</cfif>
		<!--- move past this item first, so an item that breaks the scan is skipped on the next try --->
		<cfset state.pos = i + 1>
		<cfset state.inItem = true>
		<cfset fDir = files.directory[i]>
		<cfset fName = files.name[i]>
		<cfset fType = files.type[i]>
		<cfset fSize = files.size[i]>
		<cfset sep = "/">
		<cfif find("\", fDir)><cfset sep = "\"></cfif>
		<cfset full = fDir & sep & fName>
		<cfset rel = lCase(replace(mid(full, len(root), len(full)), "\", "/", "all"))>
		<cfif reFind("/(gdm-healthscan[^/]*|\.git|\.svn|node_modules|web-inf|cfide|lucee|lucee-server|wwwroot/web-inf)(/|$)", rel)>
			<cfcontinue>
		</cfif>
		<cfset lname = lCase(fName)>
		<cfif fType EQ "Dir">
			<cfset code.folders = code.folders + 1>
			<cfif lname EQ "coldbox"><cfset fw.coldbox = true></cfif>
			<cfif lname EQ "machii"><cfset fw.machii = true></cfif>
			<cfif lname EQ "modelglue"><cfset fw.modelglue = true></cfif>
			<cfif lname EQ "wheels"><cfset fw.cfwheels = true></cfif>
			<cfif lname EQ "taffy"><cfset fw.taffy = true></cfif>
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
		<cfif fSize GT maxFileBytes>
			<cfset code.skippedLarge = code.skippedLarge + 1>
			<cfcontinue>
		</cfif>
		<cfif code.lines GT maxLines>
			<cfset code.partial = true>
			<cfcontinue>
		</cfif>
		<!--- read the file, trying twice in case it is locked for a moment --->
		<cfset src = "">
		<cfloop from="1" to="2" index="attempt">
			<cftry>
				<cffile action="read" file="#full#" variable="src" charset="iso-8859-1">
				<cfbreak>
				<cfcatch>
					<cfset src = "">
					<cfif attempt EQ 2><cfset code.unreadable = code.unreadable + 1><cfelse><cfset sleep(250)></cfif>
				</cfcatch>
			</cftry>
		</cfloop>
		<cfif len(src) EQ 0><cfcontinue></cfif>
		<cfset code.lines = code.lines + (len(src) - len(replace(src, chr(10), "", "all"))) + 1>
		<cfif ext EQ "js"><cfcontinue></cfif>
		<!--- frameworks also show in what Application.cfc extends --->
		<cfif lname EQ "application.cfc">
			<cfif reFindNoCase("extends\s*=\s*[""']framework\.one[""']", src)><cfset fw.fw1 = true></cfif>
			<cfif reFindNoCase("extends\s*=\s*[""']coldbox\.system\.Bootstrap[""']", src)><cfset fw.coldbox = true></cfif>
			<cfif reFindNoCase("extends\s*=\s*[""']taffy\.core\.api[""']", src)><cfset fw.taffy = true></cfif>
		</cfif>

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
	<cfset state.inItem = false>
</cfif>
	<cfcatch>
		<cfset failed = true>
		<cfset state.inItem = false>
		<cfset code.skippedAfterError = code.skippedAfterError + 1>
		<cfset failMsg = "The scan stopped on an error: " & cfcatch.message>
		<cfif len(cfcatch.detail)><cfset failMsg = failMsg & chr(10) & cfcatch.detail></cfif>
		<cfif isDefined("full")><cfset failMsg = failMsg & chr(10) & "While reading: " & full></cfif>
		<cfset failMsg = failMsg & chr(10) & "Nothing was deleted and the counts so far are kept. Retry carries on after this item.">
		<cfset state.lastError = failMsg>
	</cfcatch>
</cftry>

<!--- warnings shown on the page (and offline, on screen) --->
<cfset warnings = arrayNew(1)>
<cfif len(state.listError)><cfset arrayAppend(warnings, "The folder could not be listed: " & state.listError)></cfif>
<cfif files.recordCount EQ 0 AND NOT len(state.listError)><cfset arrayAppend(warnings, "The folder is empty: " & root)></cfif>
<cfif code.unreadable GT 0><cfset arrayAppend(warnings, code.unreadable & " file(s) could not be read, even on a second try (locked or no permission).")></cfif>
<cfif code.skippedLarge GT 0><cfset arrayAppend(warnings, code.skippedLarge & " file(s) over 5 MB were counted but not read.")></cfif>
<cfif code.partial><cfset arrayAppend(warnings, "Stopped reading after 500,000 lines; the rest was counted but not read.")></cfif>
<cfif code.skippedAfterError GT 0><cfset arrayAppend(warnings, code.skippedAfterError & " item(s) were skipped after an error.")></cfif>
<cfset doneCount = min(state.pos - 1, files.recordCount)>
<cfset state.busyUntil = 0>

<cfif failed OR paused>
	<cfif offline>
		<cfoutput>#failMsg##chr(10)#</cfoutput>
		<cfabort>
	</cfif>
	<cfset out = structNew()>
	<cfset out["done"] = doneCount>
	<cfset out["total"] = files.recordCount>
	<cfset out["warnings"] = warnings>
	<cfif failed>
		<cfset out["status"] = "error">
		<cfset out["message"] = "Stopped at " & doneCount & " of " & files.recordCount & " items.">
		<cfset out["error"] = failMsg>
	<cfelse>
		<cfset out["status"] = "running">
		<cfset out["message"] = "Scanning: " & doneCount & " of " & files.recordCount & " items.">
	</cfif>
	<cfcontent type="application/json; charset=utf-8" reset="true"><cfoutput>#serializeJSON(out)#</cfoutput>
	<cfabort>
</cfif>

<!--- 6. Done: add the server facts and build the summary --->
<cfset r = structNew()>
<cfset blocked = arrayNew(1)>
<cfif len(state.listError)><cfset arrayAppend(blocked, "directoryList")></cfif>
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
<!--- Engine and version --->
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

<!--- Java --->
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

<!--- Web server and OS --->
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
<cfloop array="#blocked#" index="b">
	<cfif b NEQ "directoryList"><cfset arrayAppend(warnings, "This server would not tell the scan its " & b & " details (blocked by a security setting). The rest of the scan is fine.")></cfif>
</cfloop>
<cfset code["steps"] = state.steps>

<!--- drop zero counts from the Lucee list to keep the summary short --->
<cfset luceeFound = structNew()>
<cfloop collection="#lucee#" item="k">
	<cfif lucee[k] GT 0><cfset luceeFound[lCase(k)] = lucee[k]></cfif>
</cfloop>

<cfset r["code"] = code>
<cfset r["risk"] = risk>
<cfset r["luceeBlockers"] = luceeFound>
<cfset r["frameworks"] = fw>

<!--- Exposure --->
<cfset ex = structNew()>
<cfset ex["cfideUnderSiteRoot"] = directoryExists(root & "CFIDE")>
<cfset ex["luceeAdminUnderSiteRoot"] = directoryExists(root & "lucee")>
<cfset r["exposure"] = ex>
<cfset r["blocked"] = blocked>
<cfset json = serializeJSON(r)>

<!--- 7. Deliver: offline, a file in the current folder; on a server, kept in memory for the
      "Download summary" button until the folder is deleted --->
<cfif offline>
	<cfset outFile = variables["$shell"].pwd()>
	<cfif NOT listFind("/,\", right(outFile, 1))><cfset outFile = outFile & "/"></cfif>
	<cfset outFile = outFile & "healthscan-summary.json">
	<cffile action="write" file="#outFile#" output="#json#">
	<cfoutput>Scanned #root# (#files.recordCount# items)#chr(10)#</cfoutput>
	<cfloop array="#warnings#" index="w"><cfoutput>Warning: #w##chr(10)#</cfoutput></cfloop>
	<cfoutput>Summary saved to #outFile##chr(10)#Open it to see exactly what it holds, then upload it at https://gmediagroup.us/coldfusion-developer/results (use the link from your scan email) for a free readiness report.#chr(10)#</cfoutput>
	<cfabort>
</cfif>
<cfset state["summary"] = json>
<cflock scope="application" type="exclusive" timeout="10"><cfset application[stateKey] = state></cflock>
<cfset out = structNew()>
<cfset out["status"] = "done">
<cfset out["done"] = files.recordCount>
<cfset out["total"] = files.recordCount>
<cfset out["warnings"] = warnings>
<cfset out["message"] = "Done: " & files.recordCount & " items scanned. Download the summary, upload it for your report, then delete the scan folder.">
<cfcontent type="application/json; charset=utf-8" reset="true"><cfoutput>#serializeJSON(out)#</cfoutput>
