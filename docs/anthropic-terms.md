# Claude Code and Anthropic's terms

The README has the short version. This page is the full one.

Needlbar does not include, install, modify or host Claude Code. If Claude Code is installed,
Needlbar starts that copy of `claude` on the same Mac to run `/usage`. It runs the installed
binary unmodified, under the user's own sign-in, with fixed arguments (hooks and MCP servers off)
and a minimal environment. Needlbar keeps only the rate-limit rows of its usage report and
discards the rest. Needlbar has no Claude sign-in. It does not read, store or pass on Claude credentials or session tokens, and it does
not pay for, resell or route anyone's Claude usage.

Needlbar runs `claude` without a click only if you turn that on. It is off by default, including
after an update, and Needlbar asks once. While it is off, Needlbar starts `claude` only when you
click Check now. While it is on, it runs `/usage` when Needlbar starts, when you turn it
on or show Claude again, and after a shown limit resets. It
also runs when you open the dashboard, at most once in 5 minutes, and an open that comes sooner
is dropped rather than run later. Since 2026-11-30
there is no timed run and no automatic retry after a failure; earlier releases also ran about every 15
minutes and 5 to 30 minutes after a failed automatic run. Automatic runs pause while Claude is hidden from both the menu bar
and the dashboard. Turning it off stops new automatic runs; one already started is stopped at 60
seconds at the latest.

Anthropic's [legal and compliance page](https://code.claude.com/docs/en/legal-and-compliance)
requires its Commercial Terms for "preinstalling or running Claude Code in your products or
services", with hosted sandboxes and agent infrastructure as examples. As of 2026-11-15 it does
not say whether a local app starting a user's own installed CLI is covered. Our reading is that
it is not covered. If it is covered, that section requires the Commercial Terms as well as its
conditions. Needlbar meets the conditions (the binary runs unmodified, and each user signs in with
their own account). We asked Anthropic Support on 2026-11-25. On 2026-11-30 Support replied that
it cannot give a compliance ruling and pointed to the legal page's sales contact. That form does
not accept personal email addresses and serves only large deployments, so on 2026-11-30 we asked
Support to pass the question to the team that handles the terms. Support's reply is not
Anthropic's confirmation either way.

Anthropic's [Consumer Terms](https://www.anthropic.com/legal/consumer-terms) restrict access
"through automated or non-human means" unless Anthropic explicitly permits it, and its plan limits
assume ordinary, individual usage. Support's reply quoted both and did not give permission or a
recommended frequency. So, since 2026-11-30, Needlbar no longer runs `claude` on a timer: with
automatic checks on, a run follows only an event (app start, turning checks on or showing Claude
again, a shown limit resetting), which is a few runs a day rather than about 96. The run on
opening the dashboard is one more event of that kind: it follows
a person opening the panel, at most once in 5 minutes, and only with automatic checks on. We have asked
Anthropic, through Support, whether these remaining runs are within the terms. Until Anthropic answers, this
is our reading, not Anthropic's confirmation. If Anthropic objects, a later release will stop
running `claude` without a click and keep Check now, the status-line source, last-known values
and the usage link.

Needlbar no longer shows Anthropic's Claude logo (since 2026-11-30). The
legal page allows saying in plain text that a product runs Claude Code, and requires written
permission for other uses of Anthropic's names and logos; Claude is now shown with a generic
symbol.

Needlbar is an independent project. It is not made, endorsed or sponsored by Anthropic, and it
is not affiliated with Anthropic. Claude and Claude Code are trademarks of Anthropic.
