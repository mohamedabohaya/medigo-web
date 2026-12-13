# MediGo Web

A framework-based, cloud-deployed web conversion of the MediGo clinic-booking
app, built for SDEV 3308 / MOBC 4314 (Islamic University of Gaza). The full
analysis, compliance matrix, and implementation plan this scaffold follows
live in the shared analysis doc (ask whoever ran phase 0 for the link).

**This repo is a separate, from-scratch project.** The original MediGo
mobile app and its Firebase project are untouched — this is a new codebase
and a new Firebase project (`medigo-web-dev`, not the original graduation
project).

## Structure

```
medigo_web/
  backend/    NestJS API — the only thing that talks to PostgreSQL and Firestore
  frontend/   Flutter Web app (ported from the original MediGo mobile app)
```

## Backend setup

Requires Node.js 20+, PostgreSQL running locally (or update `DATABASE_URL`).

```bash
cd backend
npm install
```

One-time local database setup (adjust if you already have Postgres running differently):

```bash
createuser -s medigo_web
psql -d postgres -c "ALTER USER medigo_web WITH PASSWORD 'medigo_dev_password';"
createdb -O medigo_web medigo_web_dev
```

```bash
cp .env.example .env   # already points at the database above; edit if yours differs
npx prisma migrate dev
npm run start:dev
```

The API listens on `http://localhost:3000`.

### Firebase Admin SDK

1. In the **new, separate** `medigo-web-dev` Firebase project (never the original MediGo project): Project settings → Service accounts → Generate new private key.
2. Save the downloaded JSON as `backend/firebase-service-account.json` (gitignored — never commit it).

## Frontend setup

Requires the Flutter SDK with web support enabled.

```bash
cd frontend
flutter pub get
flutter run -d chrome
```

Firebase config (`lib/firebase_options.dart`) is currently a placeholder.
Replace it by running `flutterfire configure` against the new
`medigo-web-dev` Firebase project — see the migration plan in the analysis
doc for the full, safe steps (this never touches the original project's data).

## What's here after phase 0

- NestJS 10 backend with Prisma + PostgreSQL wired up (`backend/prisma/schema.prisma`
  holds the relational schema: users, doctor profiles, appointments, transactions, ratings).
- Flutter Web frontend: the original app's screens and assets, with the
  `sqflite` local-database fallback removed (it has no Flutter-Web
  implementation — see the analysis doc's Risks section) and broken
  package-name imports fixed so it actually builds and runs in a browser.
- Both verified to build, boot, and serve a request/page.

Everything else — real authentication, role-based authorization, the admin
role, API endpoints the frontend actually calls, bulk operations, cloud
integrations, dashboards, tests, and deployment — is later phases, per the
implementation plan.
