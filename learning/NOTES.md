# Notes

- The user chose to keep the course inside this project. It is in `learning/` because the root `assets/` folder already holds the app's fonts and icons.
- Order: containers and images -> install Docker and run one -> local Supabase and migrations -> Dockerfile for the web version -> Compose -> Kubernetes with kind.
- `supabase/` has no CLI config file yet, so `supabase init` comes before `supabase start`. Migrations have only been run through the SQL Editor, so a local run is untested.
- The web version has not been checked. `lib/data/device_file_opener.dart` imports `dart:io`, so test it before the Dockerfile lesson.
- Never run `supabase db reset --remote`: it wipes the live database. Teach this before the first reset.
- Never put secrets in an image or a course file.
