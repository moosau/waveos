# Reporting a security problem

Please report security problems privately, not in a public issue.

Use GitHub's private vulnerability reporting for this repository: open the **Security** tab
and choose **Report a vulnerability** (or go to
<https://github.com/moosau/waveos/security/advisories/new>). The report and any
follow-up stay private until a fix is ready.

Include what the problem is, how to reproduce it, what an attacker could do, and the version
of WaveOS or the commit you saw it on.

## What is in scope

- WaveOS's own programs, shell, login and lock screens, installer, updater and scripts,
  including anything run as root or through polkit.
- The ISO build and the steps it takes to keep private data out of an image.
- Problems in third-party software should be reported to that project's own security team.

## What to expect

The project is maintained by volunteers. Reports are looked at as time allows; there is no
guaranteed response deadline. The latest release is the supported version and fixes are
released through the normal update process.
