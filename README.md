# GDM ColdFusion Health Check scan

One small folder that a developer runs offline with CommandBox, or a host drops on a ColdFusion or Lucee server, opens in a browser, and deletes. It reads version numbers and counts what is in the site, then hands back a short JSON summary. The summary goes to GDM Digital Media, which turns it into a readiness report and a fixed price for a full ColdFusion Health Check.

## What it reads

- Engine and version with update level (Adobe ColdFusion or Lucee), and edition
- Java version and vendor
- Web server, app server, operating system
- Code size: files by type, total lines, folder count
- Risk pattern counts: queries, queries with variables not in `cfqueryparam`, queries using `form`, `url` or `cookie` values directly, hard-coded query passwords, `evaluate()`, `iif()`, `cffile` uploads, `cfexecute`, Java objects
- Lucee readiness: counts of Adobe-only tags or tags that need a Lucee extension, and .NET objects
- Framework signs: ColdBox, FW/1, Fusebox, Mach-II, Model-Glue, CFWheels, Taffy
- Whether a CFIDE or Lucee admin folder sits under the site root

## The ColdFusion to Lucee scan

The same folder can be built as a Lucee scan, for owners thinking about leaving Adobe's subscription for Lucee (free and open source). It reads everything above, plus:

- More Adobe-only tags (`cfhtmltopdf`, `cfoauth`, `cfregistry`, Solr search tags, `cfwebsocket`, Ajax UI tags) and tags that behave differently (`cfform`, `cfinput`)
- Functions that are Adobe-only or need a Lucee extension: spreadsheets, PDF, ORM, REST, WebSocket, AntiSamy (`getSafeHTML`), printers, images
- Code that reaches into Adobe internals: `coldfusion.server.ServiceFactory`, `coldfusion.*` Java classes, `CFIDE.adminapi`, `server.coldfusion`, `cfusion` paths
- Code whose result can differ on Lucee: `serializeJSON`, date formatting masks, query of queries
- `Application.cfc` settings a move has to carry over (ORM, mappings, custom tag paths, REST, WebSocket channels, Java settings, inline datasources, serialization and null support)
- On Adobe ColdFusion, how many datasources (and their driver types), mappings, custom tag paths, scheduled tasks, event gateways, whether a mail server and sandbox security are set. Counts only: never datasource names, hosts, user names or passwords. A locked-down server may refuse, and the scan says so.

Build it with `python3 tools/build_scan.py --type lucee` (PowerShell: `-Type lucee`), or offline with `box execute gdm-healthscan/healthscan.cfm lucee C:\path\to\code`. It saves `luceescan-summary.json`. File-by-file detail is part of the paid move project, never this free scan.

## What it never does

- Change any file. The only thing it ever deletes is its own folder, when you press "Delete the scan folder"
- Connect to anything. The owner sends the summary
- Read data, datasource names or connection settings, admin passwords, or session and application scopes (the Lucee scan counts admin items, see below)
- Put code, file names or folder names in the summary

## Locks

- Runs only with its own key in the link (`?key=...`)
- Stops working 48 hours after it was built
- Never shows results on screen. They download as `healthscan-summary.json`. The page shows only progress, errors and warnings
- Keeps its progress in the server's memory, never on disk, and forgets it once the folder is deleted
- Ships with its own tiny `Application.cfc`, so the site's login and startup code does not run for the scan

## Three ways to run it

| Way | Touches the live server? | Best for |
| --- | --- | --- |
| 1. Offline with CommandBox | No | Developers, and anyone who will not put a file on production |
| 2. A ready-to-run copy from GDM | Yes, one folder for a few minutes | Owners and hosts who want it done for them |
| 3. Build your own server copy | Yes, one folder for a few minutes | Hosts who want to build it themselves |

### 1. Offline with CommandBox (no server, no build)

Run it on any machine that has a copy of the code and [CommandBox](https://www.ortussolutions.com/products/commandbox). Nothing runs on the live server and nothing goes in a web root.

```
box execute gdm-healthscan/healthscan.cfm C:\path\to\your\code
```

It writes `healthscan-summary.json` in the folder you ran it from. Leave the path off to scan the current folder.

Several sites on one server? List each folder. They go into one summary, with results for each site (called Site 1, Site 2 and so on) and totals:

```
box execute gdm-healthscan/healthscan.cfm C:\sites\shop C:\sites\intranet C:\sites\api
```

An offline run only sees the code, so it cannot know which ColdFusion version, update level or Java version the live server runs. Copy those from the ColdFusion Administrator (Server Settings, Settings Summary) or the Lucee Administrator (Overview), and add them when you upload the summary.

### 2. A ready-to-run copy from GDM

Request a free check at [gmediagroup.us/coldfusion-developer](https://gmediagroup.us/coldfusion-developer) with an email address at your site's domain. After you enter the code we email you, the site sends a ready-to-run copy, its link, and a short note you can forward to your hosting company if you do not have access to your webserver. Upload the summary it downloads at the link in that email, and you get your readiness report on the spot, followed by a fixed price for the full Health Check.

### 3. Build your own server copy

The `healthscan.cfm` in this repository will not run through a web server as it is. It needs a key and a build time stamped into it first, so a copy left on a server can never be opened by a stranger or reused later. Opening the unbuilt file only shows "This copy has not been built yet".

1. Build a copy:
   - Mac or Linux: `python3 tools/build_scan.py`
   - Windows: `powershell -ExecutionPolicy Bypass -File tools\build_scan.ps1`

   If the code is not in the web root, add the folder to scan: `--root D:/sites/myapp` (Python) or `-Root D:\sites\myapp` (PowerShell). The scan folder can then sit anywhere the web server will run it.
2. Upload the `out/gdm-healthscan` folder (all three files) into the web root or in a folder near it so the scanner can read the web root files. You can also make a throwaway IIS site or VHost to run it from.
3. Open `https://yoursite/gdm-healthscan/healthscan.cfm?key=KEY` within 48 hours. If other site folders sit next to the one being scanned (folders with an `Application.cfc` or `Application.cfm` at the top), the page lists them first: tick the sites to include, type any other folders on the server, and give each a name for the report if you like. Folder names stay on the page; the summary only has Site 1, Site 2 and so on, or the names you type. The page then shows a progress bar and a count of items scanned for each site, plus any errors and warnings.
4. When it says Done, press **Download summary** and check that `healthscan-summary.json` saved. You can download it again if it did not.
5. Press **Delete the scan folder**. If the server will not let it delete itself, the page says so and shows the folder to delete by hand.
6. Read the summary. If you want it explained, upload it at [gmediagroup.us/coldfusion-developer/results](https://gmediagroup.us/coldfusion-developer/results) for a free readiness report. The link in your scan email already carries your key.

The folder carries its own `Application.cfc` and a blank `index.cfm` (so opening the folder shows nothing), so the site's `Application.cfc` or `Application.cfm` (logins, redirects, FW/1, ColdBox, Model-Glue start-up) does not run for the scan. Web server rewrite rules are different: if IIS URL Rewrite, `.htaccess` or nginx sends every request to `index.cfm`, the scan page cannot be reached. Use way 1 instead.

### If something goes wrong

Nothing is lost and nothing has to be rebuilt:

- **An error or a time-out.** The scan works in steps of a few seconds and keeps its counts in the server's memory. The page shows the error as the server reported it, with a **Retry** button that carries on where it stopped. An item that caused an error is skipped on the retry and counted in the warnings.
- **A file that is locked or cannot be read.** It is tried twice, then counted as a warning and the scan carries on.
- **The download did not save.** Press **Download summary** again. The summary stays available until you delete the folder.
- **The page was closed or the browser crashed.** Open the same link again. It carries on from the last finished step. **Start over** clears the progress and scans from the beginning.
- **The server restarted.** The progress in memory is gone, so the scan starts from the beginning. The link still works until the 48 hours are up.
- **The page is open twice.** Only one step runs at a time. The other page waits.

Offline runs print progress every 500 items, and any warnings, in the terminal.

## Tested

Run in Docker on 16 Dec 2026 against a sample site with planted issues and a real 25,500-line CFML app. All engines gave matching counts:

| Engine | Image | Result |
| --- | --- | --- |
| Lucee 6.2.9 | lucee/lucee:6.2 | Pass |
| Lucee 5.4.8 | lucee/lucee:5.4 | Pass |
| Adobe ColdFusion 2025 update 15 | adobecoldfusion/coldfusion2025 | Pass |
| Adobe ColdFusion 2023 update 27 | adobecoldfusion/coldfusion2023 | Pass |
| Adobe ColdFusion 2021 update 23 | adobecoldfusion/coldfusion2021 | Pass |
| Adobe ColdFusion 2018 update 19 | adobecoldfusion/coldfusion2018 | Pass after a container restart (see notes) |

Version 0.3.0 (progress page, steps, retry, download and delete buttons) was tested in a browser on Lucee 6.2 and Adobe ColdFusion 2025, and with `tests/run_docker.sh` on Lucee 5.4 and 6.2 and Adobe ColdFusion 2021 and 2025 (all four gave the same counts), including a 3,000-item site in many steps, files removed mid-scan, a forced error, and two pages at once. The other engines in the table were tested with 0.2.0. Offline mode with 0.3.0 was tested in the CommandBox image.

Offline mode was tested with the `ortussolutions/commandbox` Docker image (its built-in Lucee 5.4 runner). The `--root` option was tested on Lucee 6.2 and Adobe ColdFusion 2025 with the code outside the web root. The PowerShell build script was tested with PowerShell 7 on Linux.

Version 0.5.0 (the Lucee scan type) was tested on Lucee 5.4 and 6.2 and Adobe ColdFusion 2018 and 2025 with a sample site of planted Adobe-only code (same counts on all four), and offline with two folders in the CommandBox image. Admin counts were read on Adobe ColdFusion 2018 and 2025 with no datasources set up, so datasource driver types are untested. A Health Check build (the default) gives the same summary as 0.4.0, plus `scanType`.

Version 0.4.0 (several sites per scan, 5,000,000-line limit) was tested with three sites on Lucee 5.4 and 6.2 and Adobe ColdFusion 2018 and 2025 (same counts on all four), in a browser on Lucee 6.2 and Adobe ColdFusion 2025, and offline with two folders in the CommandBox image. A 548,000-line app was read in full.

Expiry check tested with server clocks set to Eastern, Pacific and Tokyo time (Lucee 5.4 and 6.2, Adobe ColdFusion 2025).

Not yet tested: Adobe ColdFusion 9, 10, 11 and 2016, Windows/IIS hosts, and Windows PowerShell 5.1.

Notes:

- Adobe ColdFusion 2025 returns no regex matches on strings over about 100,000 characters, so files are scanned in pieces of about 40,000 characters and queries are found with plain string search.
- Lucee and Adobe ColdFusion cache compiled templates by path. A copy uploaded to a path that was used before can run the old key, so each build should use a new folder name if a scan is repeated on the same server.
- The ColdFusion 2018 Docker image did not see a newly copied `Application.cfc` until the container restarted. Watch for this on real 2018 servers.

To test in Docker: start a ColdFusion or Lucee container, then `tests/run_docker.sh CONTAINER PORT WEBROOT tests/sample-site`. It calls the same steps the page does. Set `STEP_SECONDS=1` to force many short steps.

## License

Source-available under the PolyForm Noncommercial License 1.0.0. See `LICENSE`.
