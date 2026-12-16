# GDM ColdFusion Health Check scan

One small folder that a developer runs offline with CommandBox, or a host drops on a ColdFusion or Lucee server, opens once, and deletes. It reads version numbers and counts what is in the site, then hands back a short JSON summary. The summary goes to GDM Digital Media, which turns it into a readiness report and a fixed price for a full ColdFusion Health Check.

## What it reads

- Engine and version with update level (Adobe ColdFusion or Lucee), and edition
- Java version and vendor
- Web server, app server, operating system
- Code size: files by type, total lines, folder count
- Risk pattern counts: queries, queries with variables not in `cfqueryparam`, queries using `form`, `url` or `cookie` values directly, hard-coded query passwords, `evaluate()`, `iif()`, `cffile` uploads, `cfexecute`, Java objects
- Lucee readiness: counts of Adobe-only tags or tags that need a Lucee extension, and .NET objects
- Framework signs: ColdBox, FW/1, Fusebox, Mach-II, Model-Glue, CFWheels
- Whether a CFIDE or Lucee admin folder sits under the site root

## What it never does

- Change any file other than deleting itself
- Connect to anything. The owner sends the summary
- Read data, datasource settings, admin passwords, or session and application scopes
- Put code, file names or folder names in the summary

## Locks

- Runs only with its own key in the link (`?key=...`)
- Stops working 48 hours after it was built
- Never shows results on screen. They download as `healthscan-summary.json`
- Tries to delete its folder after a successful run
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

An offline run only sees the code, so it cannot know which ColdFusion version, update level or Java version the live server runs. Copy those from the ColdFusion Administrator (Server Settings, Settings Summary) or the Lucee Administrator (Overview), and include them when you send the summary.

### 2. A ready-to-run copy from GDM

Request a free check at [gmediagroup.us/coldfusion-developer](https://gmediagroup.us/coldfusion-developer). We email you a ready-to-run copy, its link, and a short note you can forward to your hosting company if you do not have access to your webserver. Send back the summary it downloads and we reply with your readiness report and a fixed price for the full Health Check.

### 3. Build your own server copy

The `healthscan.cfm` in this repository will not run through a web server as it is. It needs a key and a build time stamped into it first, so a copy left on a server can never be opened by a stranger or reused later. Opening the unbuilt file only shows "This copy has not been built yet".

1. Build a copy:
   - Mac or Linux: `python3 tools/build_scan.py`
   - Windows: `powershell -ExecutionPolicy Bypass -File tools\build_scan.ps1`

   If the code is not in the web root, add the folder to scan: `--root D:/sites/myapp` (Python) or `-Root D:\sites\myapp` (PowerShell). The scan folder can then sit anywhere the web server will run it.
2. Upload the `out/gdm-healthscan` folder (all three files) into the web root or in a folder near it so the scanner can read the web root files. You can also make a throwaway IIS site or VHost to run it from.
3. Open `https://yoursite/gdm-healthscan/healthscan.cfm?key=KEY` once, within 48 hours, and save the `healthscan-summary.json` it downloads. Its a one shot run, so make sure to save the downloaded file.
4. Delete the folder if it is still there.
5. Read the summary. If you want it explained, upload it at [gmediagroup.us/coldfusion-developer](https://gmediagroup.us/coldfusion-developer) for a free readiness report.

The folder carries its own `Application.cfc` and a blank `index.cfm` (so opening the folder shows nothing), so the site's `Application.cfc` or `Application.cfm` (logins, redirects, FW/1, ColdBox, Model-Glue start-up) does not run for the scan. Web server rewrite rules are different: if IIS URL Rewrite, `.htaccess` or nginx sends every request to `index.cfm`, the scan page cannot be reached. Use way 1 instead.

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

Offline mode was tested with the `ortussolutions/commandbox` Docker image (its built-in Lucee 5.4 runner). The `--root` option was tested on Lucee 6.2 and Adobe ColdFusion 2025 with the code outside the web root. The PowerShell build script was tested with PowerShell 7 on Linux.

Not yet tested: Adobe ColdFusion 9, 10, 11 and 2016, Windows/IIS hosts, and Windows PowerShell 5.1.

Notes:

- Adobe ColdFusion 2025 returns no regex matches on strings over about 100,000 characters, so files are scanned in pieces of about 40,000 characters and queries are found with plain string search.
- Lucee and Adobe ColdFusion cache compiled templates by path. A copy uploaded to a path that was used before can run the old key, so each build should use a new folder name if a scan is repeated on the same server.
- The ColdFusion 2018 Docker image did not see a newly copied `Application.cfc` until the container restarted. Watch for this on real 2018 servers.

To test in Docker: start a ColdFusion or Lucee container, then `tests/run_docker.sh CONTAINER PORT WEBROOT tests/sample-site`.

## License

Source-available under the PolyForm Noncommercial License 1.0.0. See `LICENSE`.
