# Chai Counter

The small tea shop app of this course: a proxy, a web page, an API, a database and a cache. Each folder here is the app as it was after one module. Modules without a folder did not change the app.

| Version | What is new |
|---|---|
| `m01` | Chai Counter: web, Python API, PostgreSQL and Redis in one Compose file |
| `m08` | The same as `m01` |
| `m09` | Module 9: proxy, health checks and a file secret in one Compose file |
| `m10` | Module 10: four locks on every container, and a newer FastAPI |
| `m11` | Module 11: a watchman for the server's disk, and an example of Docker's settings |
| `m12` | Module 12: a version for every image, test, scan and deploy scripts, and the workflow |
| `m13` | Module 13: limits for every container, a cache that cleans up, and orders that do not need the cache |

## Get it
The labs need Chai Counter as a Git repository of its own. This script makes one, beside the labs folder. Run it in the folder that holds `containerization-masterclass-labs`:

```bash
sh containerization-masterclass-labs/chai-counter/make.sh
cd chai-counter
git checkout m09          # the version that your lab sheet names
```

It works only on your computer, and it never replaces a folder that is already there. Work in that new folder, not in this one.
