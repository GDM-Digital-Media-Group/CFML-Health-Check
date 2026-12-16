# GDM ColdFusion Health Check scan

One small folder that a host or developer drops on a ColdFusion or Lucee server, opens once, and deletes. It reads version numbers and counts what is in the site, then hands back a short JSON summary. The summary goes to GDM Digital Media, which turns it into a readiness report and a fixed price for a full ColdFusion Health Check.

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

## Getting a copy that runs

The `healthscan.cfm` in this repository will not run as it is. It needs a key and a build time stamped into it first, so a copy found lying on a server can never be opened by a stranger or reused later. There are two ways to get a runnable copy.

### Easiest: get one from GDM

Request a free check at [gmediagroup.us/coldfusion-developer](https://gmediagroup.us/coldfusion-developer). We email you a ready-to-run copy, its link, and a short note you can forward to your host. Send back the summary it downloads and we reply with your readiness report and a fixed price for the full Health Check.

### Or build one yourself

You can build and run your own copy for free under the license. You need this repository and either Python 3 or Windows PowerShell.

1. Build a copy:
   - Mac or Linux: `python3 tools/build_scan.py`
   - Windows: `powershell -ExecutionPolicy Bypass -File tools\build_scan.ps1`

   This makes `out/gdm-healthscan/` and prints the key.
2. Upload the `out/gdm-healthscan` folder (both files) into the site's web root.
3. Open `https://yoursite/gdm-healthscan/healthscan.cfm?key=KEY` once, within 48 hours, and save the `healthscan-summary.json` it downloads.
4. Delete the folder from the server if it is still there.
5. Read the summary. If you want it explained, upload it at [gmediagroup.us/coldfusion-developer](https://gmediagroup.us/coldfusion-developer) for a free readiness report.

Opening the unbuilt file from this repository only shows "This copy has not been built yet".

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

Not yet tested: Adobe ColdFusion 9, 10, 11 and 2016, and Windows/IIS hosts.

Notes:

- Adobe ColdFusion 2025 returns no regex matches on strings over about 100,000 characters, so files are scanned in pieces of about 40,000 characters and queries are found with plain string search.
- Lucee and Adobe ColdFusion cache compiled templates by path. A copy uploaded to a path that was used before can run the old key, so each build should use a new folder name if a scan is repeated on the same server.
- The ColdFusion 2018 Docker image did not see a newly copied `Application.cfc` until the container restarted. Watch for this on real 2018 servers.

To test in Docker: start a ColdFusion or Lucee container, then `tests/run_docker.sh CONTAINER PORT WEBROOT tests/sample-site`.

## License

Source-available under the PolyForm Noncommercial License 1.0.0. See `LICENSE`.
