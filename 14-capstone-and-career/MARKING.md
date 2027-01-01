# Your own capstone: the marking sheet (20 points)
One point for every line that you can **prove** with a command or a link. 14 or more: show it to somebody. Look at the missing ones first.

**The plan:** 1 a drawing of all boxes; 2 a script with yes or no checks; 3 you can say why each box is there.
**Images:** 4 a fixed version in every `FROM`; 5 a small base; 6 packages before code; 7 not root.
**Compose:** 8 health checks; 9 services wait for `service_healthy`; 10 a named volume, and the data survives `down` and `up`; 11 one open door; 12 a memory limit for every service.
**Security:** 13 no password in Git or in an image; 14 read-only, no capabilities, not privileged.
**Delivery:** 15 the tag is the commit; 16 the test runs before publish; 17 a bad version goes back by itself, and you have seen it.
**When it breaks:** 18 a backup that came back into an empty database; 19 you know how much data you can lose; 20 a runbook that somebody else has followed.
