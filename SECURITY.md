# Security

## Reporting a problem

Please report a security problem in the scan file privately, using the "Report a vulnerability" button on this repository's Security tab. Please do not open a public issue for it.

## Checking the copy you were sent

Every copy of `healthscan.cfm` that GDM sends is built from a tagged release in this repository. The build changes at most four lines and nothing else:

- `<cfset scanKey = "...">`, the one-time key for your copy
- `<cfset builtEpoch = "...">`, the time it was built
- `<cfset scanRoot = "...">`, the code folder to scan, only if one was set at build time
- `<cfset scanType = "...">`, `health` or `lucee`

To check a copy before uploading it, compare it with `gdm-healthscan/healthscan.cfm` from the release named in the email. Any difference other than those lines means the file is not ours. Do not run it, and tell us.

`gdm-healthscan/Application.cfc` and `gdm-healthscan/index.cfm` are sent unchanged and should match the release exactly.
