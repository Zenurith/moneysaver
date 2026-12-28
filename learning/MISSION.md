# Mission: Docker, then Kubernetes, using Money Saver

## Why
Build new skills by using Docker and Kubernetes on a real project, Money Saver, instead of on toy examples. The first real payoff is testing database migrations on this computer before running them on the live Supabase project.

## Success looks like
- Run the Supabase database on this computer in Docker, apply every migration, and pass the access check before touching the live project
- Write a Dockerfile that packages the web version of Money Saver, and explain each line
- Run that image on a small Kubernetes cluster on this computer, then scale it, update it and roll it back
- Explain when a project needs Kubernetes, and why Money Saver does not

## Constraints
- New to both: no containers run before
- Windows 11 Home, 32 GB of memory. On 28 December 2026, WSL and Docker were not installed.
- Course files live in `learning/`, apart from the app code

## Out of scope
- Moving the live database off hosted Supabase
- Paid cloud clusters
- Putting the Android app in a container: it is installed on a phone, so a container does not help it
