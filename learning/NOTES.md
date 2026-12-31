# Notes

- The user chose to keep the course inside this project. It is in `learning/` because the root `assets/` folder already holds the app's fonts and icons.
- Order: containers and images -> install Docker and run one -> local Supabase and migrations -> Dockerfile for the web version -> Compose -> Kubernetes with kind.
- Checked on 29 December 2026: virtualization is on and 118 GB is free. WSL and Docker were still not installed. The user does the install, because it needs admin rights, a restart and accepting Docker's terms.
- Lesson 2 opens with recall from lesson 1. No results from either lesson have been seen yet, so ask before writing a learning record.
- `supabase/` has no CLI config file yet, so `supabase init` comes before `supabase start`. Migrations have only been run through the SQL Editor, so a local run is untested.
- The web version has not been checked. `lib/data/device_file_opener.dart` imports `dart:io`, so test it before the Dockerfile lesson.
- Never run `supabase db reset --remote`: it wipes the live database. Teach this before the first reset.
- Never put secrets in an image or a course file.
