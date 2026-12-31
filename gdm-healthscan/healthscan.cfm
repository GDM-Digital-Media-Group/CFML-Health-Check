<!---
  GDM ColdFusion Health Check - server scan file
  ------------------------------------------------
  What it does:   reads version numbers and counts what is in a code folder.
  What it never does: change the site's files, connect anywhere, read data
                  or passwords, or put code, file names or folder names in its
                  summary.
  Lucee scan:     a copy built as a Lucee scan ("--type lucee", or "lucee" as the
                  first word offline) also counts the Adobe-only functions and
                  Application.cfc settings a move to Lucee has to deal with, and on
                  Adobe ColdFusion how many datasources, mappings, scheduled tasks
                  and similar admin items exist. Counts and driver types only: no
                  names, addresses or passwords.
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
<cfset scanType = "__SCAN_TYPE__">
<cfset ttlHours = 48>
<cfset maxLines = 5000000>
<cfset maxFileBytes = 5242880>
<cfset scanVersion = "0.5.0">
<!--- seconds of work per step on a server; each step reports progress to the page --->
<cfset stepSeconds = 5>

<!--- Several sites in one summary: shared server facts once, then one entry per site,
      plus totals across the sites so a single-site reader still sees the whole picture --->
<cffunction name="combineSites" returntype="struct" output="false">
	<cfargument name="results" type="array" required="true">
	<cfargument name="labels" type="array" required="true">
	<cfset var c = structNew()>
	<cfset var i = 0>
	<cfset var k = "">
	<cfset var e = "">
	<cfset var one = "">
	<cfset var site = "">
	<cfset var first = arguments.results[1]>
	<cfloop list="scanVersion,scanType,scannedAtUtc,mode,engine,java,server,luceeAdmin" index="k">
		<cfif structKeyExists(first, k)><cfset c[k] = first[k]></cfif>
	</cfloop>
	<cfset c["code"] = structNew()>
	<cfset c["code"]["files"] = structNew()>
	<cfset c["risk"] = structNew()>
	<cfset c["luceeBlockers"] = structNew()>
	<cfset c["frameworks"] = structNew()>
	<cfset c["exposure"] = structNew()>
	<cfset c["blocked"] = arrayNew(1)>
	<cfset c["sites"] = arrayNew(1)>
	<cfloop from="1" to="#arrayLen(arguments.results)#" index="i">
		<cfset one = arguments.results[i]>
		<cfset site = structNew()>
		<cfset site["label"] = arguments.labels[i]>
		<cfloop list="code,risk,luceeBlockers,frameworks,exposure,luceeMove" index="k">
			<cfif structKeyExists(one, k)><cfset site[k] = one[k]></cfif>
		</cfloop>
		<cfset arrayAppend(c["sites"], site)>
		<!--- totals --->
		<cfloop collection="#one.code#" item="k">
			<cfif k EQ "files">
				<cfloop collection="#one.code.files#" item="e">
					<cfif NOT structKeyExists(c.code.files, e)><cfset c.code.files[e] = 0></cfif>
					<cfset c.code.files[e] = c.code.files[e] + one.code.files[e]>
				</cfloop>
			<cfelseif isBoolean(one.code[k]) AND NOT isNumeric(one.code[k])>
				<cfif NOT structKeyExists(c.code, k)><cfset c.code[k] = false></cfif>
				<cfset c.code[k] = c.code[k] OR one.code[k]>
			<cfelseif isNumeric(one.code[k])>
				<cfif NOT structKeyExists(c.code, k)><cfset c.code[k] = 0></cfif>
				<cfset c.code[k] = c.code[k] + one.code[k]>
			</cfif>
		</cfloop>
		<cfloop list="risk,luceeBlockers" index="e">
			<cfloop collection="#one[e]#" item="k">
				<cfif NOT structKeyExists(c[e], k)><cfset c[e][k] = 0></cfif>
				<cfset c[e][k] = c[e][k] + one[e][k]>
			</cfloop>
		</cfloop>
		<cfloop list="frameworks,exposure" index="e">
			<cfloop collection="#one[e]#" item="k">
				<cfif NOT structKeyExists(c[e], k)><cfset c[e][k] = false></cfif>
				<cfset c[e][k] = c[e][k] OR one[e][k]>
			</cfloop>
		</cfloop>
		<cfif structKeyExists(one, "luceeMove")>
			<cfif NOT structKeyExists(c, "luceeMove")><cfset c["luceeMove"] = structNew()></cfif>
			<cfloop collection="#one.luceeMove#" item="e">
				<cfif NOT structKeyExists(c.luceeMove, e)><cfset c.luceeMove[e] = structNew()></cfif>
				<cfloop collection="#one.luceeMove[e]#" item="k">
					<cfset site = one.luceeMove[e][k]>
					<cfif isBoolean(site) AND NOT isNumeric(site)>
						<cfif NOT structKeyExists(c.luceeMove[e], k)><cfset c.luceeMove[e][k] = false></cfif>
						<cfset c.luceeMove[e][k] = c.luceeMove[e][k] OR site>
					<cfelse>
						<cfif NOT structKeyExists(c.luceeMove[e], k)><cfset c.luceeMove[e][k] = 0></cfif>
						<cfset c.luceeMove[e][k] = c.luceeMove[e][k] + site>
					</cfif>
				</cfloop>
			</cfloop>
		</cfif>
		<cfif structKeyExists(one, "blocked")>
			<cfloop array="#one.blocked#" index="k">
				<cfif NOT arrayFind(c.blocked, k)><cfset arrayAppend(c.blocked, k)></cfif>
			</cfloop>
		</cfif>
	</cfloop>
	<cfreturn c>
</cffunction>

<!--- Offline mode: run from the command line with CommandBox, never through a web server.
      "box execute healthscan.cfm C:\path\to\code" scans that folder on the machine it runs on.
      Only CommandBox's runner creates the $shell variable, so a web request can never switch this on. --->
<cfset offline = structKeyExists(variables, "$shell")>
<cfif left(scanType, 2) EQ "__" OR NOT listFindNoCase("health,lucee", scanType)><cfset scanType = "health"></cfif>
<cfset argStart = 1>
<cfif offline AND structKeyExists(variables, "$1") AND variables["$1"] EQ "lucee"><cfset scanType = "lucee"><cfset argStart = 2></cfif>
<cfset isLucee = (scanType EQ "lucee")>
<cfset scanTitle = "ColdFusion Health Check scan">
<cfif isLucee><cfset scanTitle = "ColdFusion to Lucee scan"></cfif>
<cfset summaryName = "healthscan-summary.json">
<cfif isLucee><cfset summaryName = "luceescan-summary.json"></cfif>
<!--- Lucee scan patterns (only used when isLucee) --->
<cfset luceeTags = "cfhtmltopdf,cfhtmltopdfitem,cfoauth,cfregistry,cfcollection,cfindex,cfsearch,cfwebsocket,cfmessagebox,cfprogressbar,cfajaximport,cfsprydataset,cfform,cfinput,cfselect,cfinterface,cfimap,cfpop,cfftp,cfldap,cfmail,cfthread,cfcache,cfscript">
<cfset luceeFuncs = structNew()>
<cfset luceeFuncs["spreadsheet"] = "\bspreadsheet[a-z]+\s*\(">
<cfset luceeFuncs["pdf"] = "\bisPDF(File|Object)\s*\(">
<cfset luceeFuncs["orm"] = "\b(entity(Load|LoadByPK|LoadByExample|New|Save|Delete|Reload|Merge|ToQuery)|orm(Flush|FlushAll|GetSession|GetSessionFactory|ClearSession|CloseSession|EvictEntity|EvictQueries|ExecuteQuery|Reload))\s*\(">
<cfset luceeFuncs["rest"] = "\brest(InitApplication|DeleteApplication|SetResponse)\s*\(">
<cfset luceeFuncs["websocket"] = "\bws(Publish|GetSubscribers|GetAllChannels|SendMessage)\s*\(">
<cfset luceeFuncs["antisamy"] = "\b(getSafeHTML|isSafeHTML)\s*\(">
<cfset luceeFuncs["printer"] = "\bgetPrinter(Info|List)\s*\(">
<cfset luceeFuncs["image"] = "\bimage[a-z]+\s*\(">
<cfset luceeFuncs["cacheRegion"] = "\bcache(Region(New|Exists|Remove)|SetProperties|GetProperties)\s*\(">
<cfset luceeFuncs["htmlParse"] = "\b(htmlParse|htmlClean)\s*\(">
<cfset luceeInternals = structNew()>
<cfset luceeInternals["serviceFactory"] = "coldfusion\.server\.ServiceFactory">
<cfset luceeInternals["coldfusionJavaClasses"] = "createObject\s*\(\s*[""']java[""']\s*,\s*[""']coldfusion\.">
<cfset luceeInternals["cfideAdminApi"] = "cfide\.adminapi">
<cfset luceeInternals["serverColdfusionScope"] = "\bserver\.coldfusion\.">
<cfset luceeInternals["getPageContext"] = "\bgetPageContext\s*\(">
<cfset luceeInternals["cfusionPaths"] = "cfusion[/\\]">
<cfset luceeBehavior = structNew()>
<cfset luceeBehavior["serializeJSON"] = "\bserializeJSON\s*\(">
<cfset luceeBehavior["dateTimeFormat"] = "\b(dateTimeFormat|lsDateTimeFormat)\s*\(">
<cfset luceeBehavior["lsParseDateTime"] = "\blsParseDateTime\s*\(">
<cfset luceeBehavior["queryOfQueries"] = "dbtype\s*=\s*[""']?query">
<cfset luceeBehavior["arrayPassedByValue"] = "\barrayAppend\s*\(\s*arguments\.">
<cfset luceeBehavior["isDefinedScoped"] = "\bisDefined\s*\(">
<cfset luceeApp = structNew()>
<cfset luceeApp["ormEnabled"] = "this\.ormEnabled\s*=\s*[""']?(true|yes)">
<cfset luceeApp["ormSettings"] = "this\.ormSettings\b">
<cfset luceeApp["wschannels"] = "this\.wschannels\b">
<cfset luceeApp["restSettings"] = "this\.restsettings\b">
<cfset luceeApp["javaSettings"] = "this\.javaSettings\b">
<cfset luceeApp["serializationSettings"] = "this\.serialization\b">
<cfset luceeApp["searchImplicitScopes"] = "this\.searchImplicitScopes\b">
<cfset luceeApp["passArrayByReference"] = "this\.passArrayByReference\b">
<cfset luceeApp["enableNullSupport"] = "this\.enableNullSupport\b">
<cfset luceeApp["inlineDatasources"] = "this\.datasources\b">
<cfset luceeApp["mappings"] = "this\.mappings\b">
<cfset luceeApp["customTagPaths"] = "this\.customTagPaths\b">
<cfset luceeApp["secureJSON"] = "this\.secureJSON\b">
<cfset luceeApp["sameFormFieldsAsArray"] = "this\.sameFormFieldsAsArray\b">
<cfset luceeApp["blockedExtForFileUpload"] = "this\.blockedExtForFileUpload\b">
<cfset luceeApp["cfapplicationTag"] = "<cfapplication\b">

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
<!--- Several sites can be scanned in one go. Offline: list several folders on the command line.
      On a server: the page offers other site folders next to this one, and any folder can be typed in. --->
<cfset siteRoots = arrayNew(1)>
<cfset siteLabels = arrayNew(1)>
<cfif offline>
	<cfloop from="#argStart#" to="50" index="n">
		<cfif structKeyExists(variables, "$" & n)><cfset arrayAppend(siteRoots, variables["$" & n])><cfelse><cfbreak></cfif>
	</cfloop>
	<cfif NOT arrayLen(siteRoots)>
		<cfif structKeyExists(variables, "$root")><cfset arrayAppend(siteRoots, variables["$root"])>
		<cfelse><cfset arrayAppend(siteRoots, variables["$shell"].pwd())></cfif>
	</cfif>
	<cfloop from="1" to="#arrayLen(siteRoots)#" index="n"><cfset arrayAppend(siteLabels, "Site " & n)></cfloop>
	<cfset defaultRoot = siteRoots[1]>
<cfelseif len(scanRoot) AND left(scanRoot, 2) NEQ "__">
	<cfset defaultRoot = scanRoot>
<cfelse>
	<cfset defaultRoot = getDirectoryFromPath(left(scanDir, len(scanDir) - 1))>
</cfif>
<cfif NOT listFind("/,\", right(defaultRoot, 1))><cfset defaultRoot = defaultRoot & "/"></cfif>
<cfset root = defaultRoot>

<cfset action = "page">
<cfif offline><cfset action = "step">
<cfelseif structKeyExists(url, "do") AND listFindNoCase("step,get,finish,restart,begin", url.do)><cfset action = lCase(url.do)></cfif>

<cfif NOT offline>
	<!--- the sites chosen on the page, kept in memory for this key --->
	<cfset sitesKey = "sites_" & hash(scanKey)>
	<cfset chosen = arrayNew(1)>
	<cflock scope="application" type="readonly" timeout="10">
		<cfif structKeyExists(application, sitesKey)><cfset chosen = application[sitesKey]></cfif>
	</cflock>
	<cfif NOT arrayLen(chosen)>
		<cfset one = structNew()><cfset one["root"] = defaultRoot><cfset one["label"] = "Site 1">
		<cfset arrayAppend(chosen, one)>
	</cfif>
	<cfloop array="#chosen#" index="one">
		<cfset arrayAppend(siteRoots, one.root)><cfset arrayAppend(siteLabels, one.label)>
	</cfloop>
	<cfset siteNo = 1>
	<cfif structKeyExists(url, "site") AND isValid("integer", url.site) AND url.site GTE 1 AND url.site LTE arrayLen(siteRoots)>
		<cfset siteNo = url.site>
	</cfif>
	<cfset root = siteRoots[siteNo]>
</cfif>
<cfset stateKey = "scan_" & hash(scanKey & "|" & root)>

<!--- 3. The progress page (no results on it; it calls the steps below) --->
<cfif action EQ "page">
<cfset rootExists = directoryExists(defaultRoot)>
<!--- other site folders next to this one: folders beside the default folder that have an
      Application.cfc or Application.cfm at the top. Shown on this page only, never in the summary. --->
<cfset nearby = arrayNew(1)>
<cftry>
	<cfset parentDir = getDirectoryFromPath(left(defaultRoot, len(defaultRoot) - 1))>
	<cfif len(parentDir) AND parentDir NEQ defaultRoot>
		<cfdirectory action="list" directory="#parentDir#" type="dir" name="sib" sort="name">
		<cfloop query="sib">
			<cfset cand = parentDir & sib.name & "/">
			<cfif arrayLen(nearby) LT 40 AND cand NEQ defaultRoot AND NOT reFindNoCase("^(gdm-healthscan|cfide|lucee|web-inf|\.)", sib.name)
				AND (fileExists(cand & "Application.cfc") OR fileExists(cand & "Application.cfm"))>
				<cfset arrayAppend(nearby, cand)>
			</cfif>
		</cfloop>
	</cfif>
	<cfcatch></cfcatch>
</cftry>
<cfset nearbyJs = "">
<cfloop array="#nearby#" index="cand"><cfset nearbyJs = listAppend(nearbyJs, """" & jsStringFormat(cand) & """")></cfloop>
<!--- plain replace instead of htmlEditFormat, which newer engines dropped --->
<cfset rootHtml = replace(replace(replace(replace(root, "&", "&amp;", "all"), "<", "&lt;", "all"), ">", "&gt;", "all"), """", "&quot;", "all")>
<cfcontent type="text/html; charset=utf-8" reset="true"><cfoutput><!DOCTYPE html>
<html lang="en"><head><meta charset="utf-8"><meta name="robots" content="noindex,nofollow">
<title>#scanTitle#</title>
<style>
body{font:16px/1.5 system-ui,-apple-system,"Segoe UI",Arial,sans-serif;max-width:720px;margin:40px auto;padding:0 20px;color:##111}
h1{font-size:22px;margin:0 0 4px}.sub{color:##555;margin:0 0 24px}
.bar{height:18px;background:##e5e5e5;border-radius:3px;overflow:hidden}.fill{height:100%;width:0;background:##111;transition:width .3s}
##status{margin:12px 0;font-weight:600}.box{border:1px solid ##ccc;border-left:4px solid ##d4a000;padding:10px 14px;margin:14px 0;white-space:pre-wrap;word-break:break-word}
.err{border-left-color:##c00}.ok{border-left-color:##090}button,a.btn{font:inherit;padding:8px 16px;margin:6px 8px 0 0;border:1px solid ##111;background:##111;color:##fff;border-radius:3px;cursor:pointer;text-decoration:none;display:inline-block}
button.alt{background:##fff;color:##111}.hide{display:none!important}code{background:##f2f2f2;padding:1px 4px}
</style></head><body>
<h1>#scanTitle#</h1>
<p class="sub">Code, file names and folder names never go into the summary.</p>
<div id="pick" class="hide">
<p><b>Which sites should this scan cover?</b> Tick the ones you want, or add other folders on this server, one per line. Each site gets its own results.</p>
<div id="picklist"></div>
<p><textarea id="extra" rows="3" style="width:100%;font:inherit" placeholder="Other site folders, one per line, e.g. D:\sites\shop  (add | and a name to name it: D:\sites\shop | Shop)"></textarea></p>
<p class="sub" style="margin:0">Folder names stay on this page. In your report the sites are called Site 1, Site 2 and so on, unless you give them a name here.</p>
<button id="begin" style="margin-bottom:20px">Start scan</button>
</div>
<div class="bar" id="bar"><div class="fill" id="fill"></div></div>
<div id="status">Starting...</div>
<div id="sitestatus" class="sub"></div>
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
var site=1,sites=1,labels=["Site 1"];
function call(what,cb,body){
	var x=new XMLHttpRequest();
	x.open(body?"POST":"GET",base+"&do="+what+"&site="+site+"&t="+new Date().getTime(),true);
	if(body)x.setRequestHeader("Content-Type","application/x-www-form-urlencoded");
	x.onreadystatechange=function(){
		if(x.readyState!==4)return;
		var d=null;try{d=JSON.parse(x.responseText);}catch(e){}
		cb(x.status,d,x.responseText);
	};
	x.send(body||null);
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
		var part=d.total?d.done/d.total:1;
		$("fill").style.width=Math.floor(100*((site-1)+part)/sites)+"%";
		$("status").textContent=d.message;
		$("sitestatus").textContent=sites>1?(labels[site-1]+" ("+site+" of "+sites+")"):"";
		warnings(d.warnings);
		if(d.status==="running"){setTimeout(step,100);}
		else if(d.status==="error"){$("err").textContent=(sites>1?labels[site-1]+": ":"")+d.error;show("err",true);show("retry",true);show("restart",true);}
		else if(d.status==="done"){
			if(site<sites){site++;setTimeout(step,100);return;}
			if(sites>1){$("sitestatus").textContent="";}
			if(sites>1)$("status").textContent="Done: all "+sites+" sites scanned. Download the summary, upload it for your report, then delete the scan folder.";
			show("get",true);show("finish",true);show("restart",true);}
	});
}
$("retry").onclick=step;
$("restart").onclick=function(){call("restart",function(){$("fill").style.width="0";site=1;show("get",false);show("finish",false);show("restart",false);show("warn",false);show("err",false);$("status").textContent="";$("sitestatus").textContent="";showPick();});};
var nearby=[#nearbyJs#],home="#jsStringFormat(defaultRoot)#";
function esc(t){return t.replace(/&/g,"&amp;").replace(/</g,"&lt;").replace(/"/g,"&quot;");}
function showPick(){
	var h="",all=[home].concat(nearby);
	for(var i=0;i<all.length;i++){h+="<div style=\"margin:4px 0\"><label><input type=\"checkbox\" class=\"pk\" value=\""+esc(all[i])+"\""+(i===0?" checked":"")+"> <code>"+esc(all[i])+"</code></label> <input class=\"nm\" maxlength=\"60\" placeholder=\"name in report (optional)\" style=\"font:inherit;font-size:14px;margin-left:8px\"></div>";}
	$("picklist").innerHTML=h;show("pick",true);show("bar",false);$("status").textContent="Choose the sites to scan.";
}
$("begin").onclick=function(){
	var roots=[],boxes=document.getElementsByClassName("pk"),names=document.getElementsByClassName("nm");
	function clean(t){return t.replace(/[\t\r\n]/g," ").replace(/^\s+|\s+$/g,"");}
	for(var i=0;i<boxes.length;i++){if(boxes[i].checked)roots.push(boxes[i].value+"\t"+clean(names[i].value));}
	var more=$("extra").value.split(/\r?\n/);
	for(var j=0;j<more.length;j++){var t=more[j].split("|");var f=clean(t[0]);if(f)roots.push(f+"\t"+clean(t.slice(1).join("|")));}
	if(!roots.length){$("err").textContent="Tick at least one site, or type a folder.";show("err",true);return;}
	show("err",false);
	call("begin",function(code,d,raw){
		if(!d||d.status!=="ok"){$("err").textContent=(d&&d.error)?d.error:("HTTP "+code+": "+(raw||"").substring(0,2000));show("err",true);return;}
		sites=d.labels.length;labels=d.labels;site=1;show("pick",false);show("bar",true);step();
	},"roots="+encodeURIComponent(roots.join("\n")));
};
var upload="https://gmediagroup.us/coldfusion-developer/results?key=#urlEncodedFormat(scanKey)#";
$("get").onclick=function(){$("done").innerHTML="Your browser should now save #summaryName#. Open it to see exactly what it holds. Then upload it at <a href=\""+upload+"\" target=\"_blank\" rel=\"noopener\">gmediagroup.us/coldfusion-developer/results</a> for your free readiness report, and press \"Delete the scan folder\".";show("done",true);};
$("finish").onclick=function(){
	if(!window.confirm("Delete the scan folder from this server now?"))return;
	call("finish",function(code,d,raw){
		if(d&&d.status==="deleted"){$("done").textContent=d.message;show("done",true);show("get",false);show("finish",false);show("restart",false);}
		else{$("err").textContent=(d&&d.error)?d.error:("HTTP "+code+": "+(raw||"").substring(0,2000));show("err",true);}
	});
};
if(nearby.length){showPick();}
<cfif rootExists>else{step();}<cfelse>else{$("status").textContent="Stopped.";$("err").textContent="The folder to scan was not found: #jsStringFormat(defaultRoot)#\nType the code folder below, or rebuild the scan with --root set to it.";show("err",true);showPick();}</cfif>
})();
</script>
</body></html></cfoutput>
<cfabort>
</cfif>

<!--- 4. Small actions: choose sites, download the finished summary, delete the folder, start over --->
<cfif action EQ "begin">
	<cfset out = structNew()>
	<cfset picked = arrayNew(1)>
	<cfset bad = "">
	<cfif structKeyExists(form, "roots")>
		<cfloop list="#form.roots#" index="line" delimiters="#chr(10)##chr(13)#">
			<cfset one = trim(listFirst(line & chr(9), chr(9)))>
			<cfset nm = "">
			<cfif find(chr(9), line)><cfset nm = trim(mid(line, find(chr(9), line) + 1, 200))></cfif>
			<cfset nm = left(reReplace(nm, "[<>""\x00-\x1f]", "", "all"), 60)>
			<cfif len(one)>
				<cfif NOT listFind("/,\", right(one, 1))><cfset one = one & "/"></cfif>
				<cfif NOT directoryExists(one)><cfset bad = bad & chr(10) & "- " & one>
				<cfelseif arrayLen(picked) LT 20>
					<cfset dup = false>
					<cfloop array="#picked#" index="p"><cfif p.root EQ one><cfset dup = true></cfif></cfloop>
					<cfif NOT dup>
						<cfset p = structNew()><cfset p["root"] = one><cfset p["label"] = "Site " & (arrayLen(picked) + 1)>
						<cfif len(nm)><cfset p["label"] = nm></cfif>
						<cfset arrayAppend(picked, p)>
					</cfif>
				</cfif>
			</cfif>
		</cfloop>
	</cfif>
	<cfif len(bad)>
		<cfset out["status"] = "error">
		<cfset out["error"] = "These folders were not found on this server:" & bad>
	<cfelseif NOT arrayLen(picked)>
		<cfset out["status"] = "error">
		<cfset out["error"] = "Choose at least one site folder.">
	<cfelse>
		<cflock scope="application" type="exclusive" timeout="10">
			<cfloop array="#picked#" index="p"><cfset structDelete(application, "scan_" & hash(scanKey & "|" & p.root))></cfloop>
			<cfset application[sitesKey] = picked>
		</cflock>
		<cfset out["status"] = "ok">
		<cfset out["labels"] = arrayNew(1)>
		<cfloop array="#picked#" index="p"><cfset arrayAppend(out["labels"], p.label)></cfloop>
	</cfif>
	<cfcontent type="application/json; charset=utf-8" reset="true"><cfoutput>#serializeJSON(out)#</cfoutput>
	<cfabort>
</cfif>

<cfif action EQ "get">
	<cfset summary = "">
	<cfset parts = arrayNew(1)>
	<cflock scope="application" type="readonly" timeout="10">
		<cfloop array="#siteRoots#" index="one">
			<cfset k = "scan_" & hash(scanKey & "|" & one)>
			<cfif structKeyExists(application, k) AND structKeyExists(application[k], "summary")><cfset arrayAppend(parts, application[k].summary)></cfif>
		</cfloop>
	</cflock>
	<cfif arrayLen(siteRoots) EQ 1 AND arrayLen(parts) EQ 1>
		<cfset summary = parts[1]>
	<cfelseif arrayLen(parts) EQ arrayLen(siteRoots)>
		<cfset results = arrayNew(1)>
		<cfloop array="#parts#" index="one"><cfset arrayAppend(results, deserializeJSON(one))></cfloop>
		<cfset summary = serializeJSON(combineSites(results, siteLabels))>
	</cfif>
	<cfif NOT len(summary)>
		<cfheader statuscode="409">
		<cfcontent type="text/plain" reset="true"><cfoutput>There is no finished scan to download yet. Open this page without "&do=get" to run it.</cfoutput>
		<cfabort>
	</cfif>
	<cfheader name="Content-Disposition" value="attachment; filename=#summaryName#">
	<cfheader name="Cache-Control" value="no-store">
	<cfcontent type="application/json; charset=utf-8" reset="true"><cfoutput>#summary#</cfoutput>
	<cfabort>
</cfif>

<cfif action EQ "restart">
	<cflock scope="application" type="exclusive" timeout="10">
		<cfloop array="#siteRoots#" index="one"><cfset structDelete(application, "scan_" & hash(scanKey & "|" & one))></cfloop>
		<cfset structDelete(application, sitesKey)>
	</cflock>
	<cfset out = structNew()><cfset out["status"] = "restarted">
	<cfcontent type="application/json; charset=utf-8" reset="true"><cfoutput>#serializeJSON(out)#</cfoutput>
	<cfabort>
</cfif>

<cfif action EQ "finish">
	<cfset out = structNew()>
	<cflock scope="application" type="exclusive" timeout="10">
		<cfloop array="#siteRoots#" index="one"><cfset structDelete(application, "scan_" & hash(scanKey & "|" & one))></cfloop>
		<cfset structDelete(application, sitesKey)>
	</cflock>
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
<cfset offlineResults = arrayNew(1)>
<cfset loopRoots = siteRoots>
<cfif NOT offline><cfset loopRoots = arrayNew(1)><cfset arrayAppend(loopRoots, root)></cfif>
<cfloop from="1" to="#arrayLen(loopRoots)#" index="siteIdx">
<cfset root = loopRoots[siteIdx]>
<cfif NOT listFind("/,\", right(root, 1))><cfset root = root & "/"></cfif>
<cfset stateKey = "scan_" & hash(scanKey & "|" & root)>
<cfif offline AND arrayLen(loopRoots) GT 1><cftry><cfset variables["$shell"].printString(siteLabels[siteIdx] & ": " & root & chr(10))><cfcatch></cfcatch></cftry></cfif>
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

	<!--- Lucee scan only: more Adobe-only tags, Adobe-only or extension functions, Adobe internals,
	      behaviour that differs, and Application.cfc settings a move has to handle --->
	<cfset lm = structNew()>
	<cfset lm["tags"] = structNew()>
	<cfset lm["functions"] = structNew()>
	<cfset lm["internals"] = structNew()>
	<cfset lm["behavior"] = structNew()>
	<cfset lm["appSettings"] = structNew()>
	<cfif isLucee>
		<cfloop list="#luceeTags#" index="t"><cfset lm.tags[t] = 0></cfloop>
		<cfloop list="#structKeyList(luceeFuncs)#" index="t"><cfset lm.functions[t] = 0></cfloop>
		<cfloop list="#structKeyList(luceeInternals)#" index="t"><cfset lm.internals[t] = 0></cfloop>
		<cfloop list="#structKeyList(luceeBehavior)#" index="t"><cfset lm.behavior[t] = 0></cfloop>
		<cfloop list="#structKeyList(luceeApp)#" index="t"><cfset lm.appSettings[t] = false></cfloop>
	</cfif>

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
	<cfset state["lm"] = lm>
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
<cfset lm = state.lm>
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
			<cfif isLucee>
				<cfloop list="#luceeTags#" index="t">
					<cfif findNoCase("<" & t, chunk)><cfset lm.tags[t] = lm.tags[t] + arrayLen(reMatchNoCase("<" & t & "\b", chunk))></cfif>
				</cfloop>
				<cfloop collection="#luceeFuncs#" item="t"><cfset lm.functions[t] = lm.functions[t] + arrayLen(reMatchNoCase(luceeFuncs[t], chunk))></cfloop>
				<cfloop collection="#luceeInternals#" item="t"><cfset lm.internals[t] = lm.internals[t] + arrayLen(reMatchNoCase(luceeInternals[t], chunk))></cfloop>
				<cfloop collection="#luceeBehavior#" item="t"><cfset lm.behavior[t] = lm.behavior[t] + arrayLen(reMatchNoCase(luceeBehavior[t], chunk))></cfloop>
				<cfif lname EQ "application.cfc" OR lname EQ "application.cfm">
					<cfloop collection="#luceeApp#" item="t"><cfif reFindNoCase(luceeApp[t], chunk)><cfset lm.appSettings[t] = true></cfif></cfloop>
				</cfif>
			</cfif>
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
<cfif code.partial><cfset arrayAppend(warnings, "Reached the 5,000,000-line limit; the rest was counted but not read.")></cfif>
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
<cfset r["scanType"] = scanType>
<cfif isLucee>
	<!--- keep only what was found --->
	<cfset mv = structNew()>
	<cfloop list="tags,functions,internals,behavior,appSettings" index="g">
		<cfset mv[g] = structNew()>
		<cfloop collection="#lm[g]#" item="k">
			<cfif (isBoolean(lm[g][k]) AND NOT isNumeric(lm[g][k]) AND lm[g][k]) OR (isNumeric(lm[g][k]) AND lm[g][k] GT 0)><cfset mv[g][k] = lm[g][k]></cfif>
		</cfloop>
	</cfloop>
	<cfset r["luceeMove"] = mv>
	<!--- Adobe ColdFusion admin: how many of each item a move has to recreate. Counts and driver
	      types only; never names, hosts, user names or passwords. A locked-down server may refuse. --->
	<cfset adm = structNew()>
	<cfif NOT offline AND NOT structKeyExists(server, "lucee")>
		<cftry>
			<cfset sf = createObject("java", "coldfusion.server.ServiceFactory")>
			<cftry>
				<cfset adm["datasources"] = arrayLen(sf.getDataSourceService().getNames())>
				<cfset drv = structNew()>
				<cfset dsns = structNew()>
				<cfif adm.datasources GT 0><cftry><cfset dsns = sf.getDataSourceService().getDatasources()><cfcatch></cfcatch></cftry></cfif>
				<cfloop collection="#dsns#" item="k">
					<cftry>
						<cfset d = dsns[k]>
						<cfset dn = "other">
						<cfif structKeyExists(d, "driver") AND len(d.driver)><cfset dn = lCase(reReplace(d.driver, "[^A-Za-z0-9 ._-]", "", "all"))></cfif>
						<cfif NOT structKeyExists(drv, dn)><cfset drv[dn] = 0></cfif>
						<cfset drv[dn] = drv[dn] + 1>
						<cfcatch></cfcatch>
					</cftry>
				</cfloop>
				<cfset adm["datasourceDrivers"] = drv>
				<cfcatch><cfset arrayAppend(blocked, "datasources")></cfcatch>
			</cftry>
			<cftry><cfset adm["mappings"] = structCount(sf.getRuntimeService().getMappings())><cfcatch></cfcatch></cftry>
			<cftry><cfset adm["customTagPaths"] = structCount(sf.getRuntimeService().getCustomtags())><cfcatch></cfcatch></cftry>
			<cftry><cfset adm["scheduledTasks"] = arrayLen(sf.getCronService().listAll())><cfcatch></cfcatch></cftry>
			<cftry><cfset adm["mailServerSet"] = len(sf.getMailSpoolService().getServer()) GT 0><cfcatch></cfcatch></cftry>
			<cftry><cfset adm["eventGateways"] = arrayLen(sf.getEventProcessorService().getGatewayInstances())><cfcatch></cfcatch></cftry>
			<cftry><cfset adm["sandboxSecurity"] = sf.getSecurityService().isSandboxSecurityEnabled()><cfcatch></cfcatch></cftry>
			<cfcatch><cfset arrayAppend(blocked, "adminSettings")></cfcatch>
		</cftry>
	</cfif>
	<cfset r["luceeAdmin"] = adm>
	<cfif arrayFind(blocked, "adminSettings") OR arrayFind(blocked, "datasources")><cfset arrayAppend(warnings, "This server would not let the scan count its admin settings (datasources, mappings, scheduled tasks). Note them by hand from the ColdFusion Administrator if you can. The code results are fine.")></cfif>
</cfif>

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
	<cfset arrayAppend(offlineResults, r)>
	<cftry>
		<cfset variables["$shell"].printString("Scanned " & root & " (" & files.recordCount & " items)" & chr(10))>
		<cfloop array="#warnings#" index="w"><cfset variables["$shell"].printString("Warning: " & w & chr(10))></cfloop>
		<cfcatch></cfcatch>
	</cftry>
	<cfcontinue>
</cfif>
<cfset state["summary"] = json>
<cflock scope="application" type="exclusive" timeout="10"><cfset application[stateKey] = state></cflock>
<cfset out = structNew()>
<cfset out["status"] = "done">
<cfset out["done"] = files.recordCount>
<cfset out["total"] = files.recordCount>
<cfset out["warnings"] = warnings>
<cfset out["message"] = "Done: " & files.recordCount & " items scanned. Download the summary, upload it for your report, then delete the scan folder.">
<cfif arrayLen(siteRoots) GT 1><cfset out["message"] = "Done: " & files.recordCount & " items scanned in " & siteLabels[siteNo] & "."></cfif>
<cfcontent type="application/json; charset=utf-8" reset="true"><cfoutput>#serializeJSON(out)#</cfoutput>
</cfloop>

<!--- offline: one summary file for all the folders given --->
<cfif offline AND arrayLen(offlineResults)>
	<cfif arrayLen(offlineResults) EQ 1><cfset json = serializeJSON(offlineResults[1])>
	<cfelse><cfset json = serializeJSON(combineSites(offlineResults, siteLabels))></cfif>
	<cfset outFile = variables["$shell"].pwd()>
	<cfif NOT listFind("/,\", right(outFile, 1))><cfset outFile = outFile & "/"></cfif>
	<cfset outFile = outFile & summaryName>
	<cffile action="write" file="#outFile#" output="#json#">
	<cfoutput>Summary saved to #outFile##chr(10)#Open it to see exactly what it holds, then upload it at https://gmediagroup.us/coldfusion-developer/results (use the link from your scan email) for a free readiness report.#chr(10)#</cfoutput>
</cfif>
