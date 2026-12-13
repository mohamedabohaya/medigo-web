# MediGo Web

A framework-based, cloud-deployed web conversion of the MediGo clinic-booking
app, built for SDEV 3308 / MOBC 4314 (Islamic University of Gaza). The full
analysis, compliance matrix, and implementation plan this scaffold follows
live in the shared analysis doc (ask whoever ran phase 0 for the link).

**This repo is a separate, from-scratch project.** The original MediGo
mobile app and its Firebase project are untouched — this is a new codebase
and a new Firebase project, `medigo-web-dev` (not the original
`medigo-graduation-project`).

**Firebase project status: live.** `medigo-web-dev` exists, with Firestore
(region `eur3`) and Email/Password Authentication both enabled, a Flutter
Web app registered, and a backend service-account key generated. Verified
end to end: a real Firebase sign-up → real ID token → `FirebaseAuthGuard`
→ Postgres user lookup → role check → booking → computed fee, all working
together against the real project. Each teammate still needs their own
copy of `backend/firebase-service-account.json` (see below — it's
gitignored, generate your own or ask for a copy) and to run
`flutterfire configure --project=medigo-web-dev --platforms=web` once in
`frontend/` (already done and committed for this checkout).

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

The API listens on `http://localhost:3000`. Optionally seed one demo doctor
so the frontend has something real to show without a Firebase signup flow:
`npm run seed`.

### Firebase Admin SDK

The project already exists (see "Firebase project status" above) — each
teammate just needs their own key:

1. Open the **`medigo-web-dev`** Firebase project (never the original
   `medigo-graduation-project`): Project settings → Service accounts →
   Generate new private key.
2. Save the downloaded JSON as `backend/firebase-service-account.json`
   (gitignored — never commit it).

## Frontend setup

Requires the Flutter SDK with web support enabled.

```bash
cd frontend
flutter pub get
flutter run -d chrome
```

Firebase config (`lib/firebase_options.dart`) is already configured for
the real `medigo-web-dev` project (regenerated via `flutterfire configure`
and committed) — nothing to do here unless you need to reconfigure it.

The doctor search screen already calls the real backend (`http://localhost:3000`
by default — override with `--dart-define=API_BASE_URL=...`), so run the
backend (and `npm run seed`) first if you want to see real doctors instead
of an empty list.

## What's here

**Phase 0 — setup:**
- NestJS 10 backend with Prisma + PostgreSQL wired up (`backend/prisma/schema.prisma`
  holds the relational schema: users, doctor profiles, appointments, transactions, ratings).
- Flutter Web frontend: the original app's screens and assets, with the
  `sqflite` local-database fallback removed (it has no Flutter-Web
  implementation — see the analysis doc's Risks section) and broken
  package-name imports fixed so it actually builds and runs in a browser.

**Phase 1 — backend foundation (started):**
- `FirebaseAuthGuard` (global) — verifies the Firebase ID token server-side,
  then loads the matching Postgres `User` row onto the request. Routes are
  protected by default; mark one `@Public()` to opt out (see `AppController`).
- `RolesGuard` (global) — `@Roles(Role.ADMIN)` on a controller/handler
  enforces it against the authenticated user's real role, not a client claim.
- `RequestLoggerMiddleware` — logs method/path/status/duration for every request.
- `AllExceptionsFilter` — every error, thrown anywhere, comes back as the
  same `{ statusCode, path, timestamp, message }` shape, and unexpected ones
  get logged server-side.
- `UsersModule` — Prisma-backed lookup/creation of the `User` row for a
  Firebase account; `GET /users/me` is the first real protected endpoint.
- All of it builds, boots, and has a passing test suite (`npm test`) even
  without real Firebase credentials yet — protected routes correctly
  503 with a clear message instead of crashing the app.
- `DoctorsModule` — public search (`GET /doctors`, real filter/sort/pagination
  via Prisma `where`/`orderBy`/`skip`/`take`, not a client-side filter over
  everything) and a doctor's own profile create/update.
- `AppointmentsModule` — `POST /appointments` books a visit *and* computes +
  stores a `Transaction` (consultation fee + 10% platform fee) in the same
  write — the spec's "business process with computation, stored as output".
  Plus list-own, cancel, and mark-done, each checking the caller actually
  owns the row before touching it.
- `fee-calculator.ts` is a plain, independently unit-tested function — the
  computation itself has nothing to do with HTTP or the database.
- `AdminModule` (`@Roles(Role.ADMIN)` on the whole controller) — the piece
  the original app never actually had. `FirestoreService` is the only place
  in the backend that touches Firestore (its `doctorRequests` collection).
  `POST /admin/doctor-requests/bulk-approve` is the spec's required bulk
  operation: one call approves many pending applications, upserting a
  Postgres `User` (role `DOCTOR`) for each and marking each Firestore
  document `approved` in one batch — a request that's missing or already
  decided is reported back as skipped, not silently approved.
  `bulk-reject` is the same shape with a reason instead.
- `AdminService` has its own unit tests (a fake Firestore double, no
  emulator needed) covering the approve/reject/skip/failure paths.
- `RatingsModule` — `POST /ratings` rates a completed, owned, not-yet-rated
  appointment, then recomputes the doctor's `ratingAvg`/`ratingCount` from
  every Rating row (mirrors the original app's running-average transaction).
  Unit-tested with a mocked Prisma transaction.
- `DashboardModule` — `GET /dashboard/doctor/me` (appointment counts by
  status, total earnings, rating) and `GET /dashboard/admin` (patient/doctor/
  appointment counts, total revenue, pending-request count from Firestore):
  real aggregate queries, not a static list.
- Both cloud integrations are real and working, not stubs:
  - **Send/trigger** — `EmailService` (Resend's REST API via plain `fetch`,
    no SDK) fires on booking confirmation and doctor approval. With no
    `EMAIL_API_KEY` set it logs instead of sending, so everything else keeps
    working without an email account.
  - **Retrieve/use** — `GeocodingService` (OpenStreetMap Nominatim, **no
    API key needed at all**) turns a doctor's clinic address into
    `clinicLat`/`clinicLng` on profile create/update. Verified live against
    the real Nominatim API during development.

**Phase 3 — frontend wired to the real API (started):**
- `lib/api_client.dart` — the one place in Flutter that calls the backend
  (`GET /doctors`, `GET /doctors/:id` so far). Per the proposed
  architecture, this replaces talking to Firestore directly; base URL is
  overridable with `--dart-define=API_BASE_URL=...` for later deployment.
- `lib/doctor_adapter.dart` — translates the backend's `DoctorProfile` JSON
  into the legacy field names (`mainSpecialty`, `fullAddress`, ...) the
  existing screens already read, so `doctor_details_screen.dart`,
  `confirm_screen.dart`, etc. keep working unmodified while only the data
  *source* moves.
- `doctor_screen.dart` now fetches from the real API instead of a Firestore
  stream. Verified live in a browser with the backend running and a seeded
  doctor: real PostgreSQL data (name, specialty, rating, address, price)
  renders correctly, and tapping through to the details screen works with
  no crashes.
- `lib/responsive.dart` — shared breakpoints (`isTablet`/`isDesktop`) and a
  `CenteredContent` wrapper so a screen branches its layout instead of just
  stretching a phone-width column across a monitor.
- `navigation.dart` now shows a `NavigationRail` (tablet/desktop width) or
  the original `BottomNavigationBar` (phone width) for the same three
  destinations — "appropriate web navigation" from the spec. Verified live
  at phone (375px), tablet (768px), and desktop (≥1100px) widths: the rail
  appears/disappears at the right breakpoints and the home screen layout
  reads cleanly at all three.
- `doctor_screen.dart`'s list is now centered with a max width on wide
  screens instead of stretching edge-to-edge.
- **Real patient authentication**, replacing the hardcoded "1234" OTP:
  - Backend: `FirebaseTokenService` (shared token verification), and
    `POST /users/register` — `@Public()` because a brand-new Firebase
    account has no Postgres row yet, but it still verifies the token
    itself. Idempotent: calling it again just returns the existing user.
  - Frontend: `lib/auth_service.dart` wraps Firebase email/password
    sign-up/sign-in/sign-out and calls the register endpoint right after
    sign-up; `lib/patient_auth_screen.dart` is the real login/register UI
    (replacing `PhoneScreen`/`OTPScreen` for patients — doctor sign-up is
    unchanged, still a separate, not-yet-migrated flow); `main.dart`'s
    startup check now looks for a real Firebase session first.
  - Verified live, through the actual UI, in order: register a brand-new
    account → reload the page (session persists, skips straight past the
    login screen) → log out (returns to the role-choice screen) → reload
    again (stays logged out) → log back in with the same email/password.
    Every step confirmed against the real `medigo-web-dev` project.
- **Booking is wired to the real API.** `ApiClient.bookAppointment` calls
  `POST /appointments` with the signed-in patient's token;
  `confirm_screen.dart` calls it instead of the old Firestore write, maps
  `clinic`/`home` to the backend's `ServiceType` enum, and derives a
  `scheduledAt` from the (still UI-placeholder) day/time slot. Verified
  live end to end through the actual UI — search → details → pick a slot
  → confirm → success screen — and confirmed in Postgres: the right
  patient, the right doctor, and the fee transaction (120 + 10% = 132)
  all correct.
- **Ask a Doctor is wired to the real API**, both sides:
  - Backend: a new `QuestionsModule` — `POST /questions` (ask),
    `GET /questions/me` (patient's own, newest first), `GET
    /questions/doctor/me` (any doctor of the matching specialty can pick
    one up — patients ask a specialty, not a specific doctor), and `POST
    /questions/:id/answer` (rejects with 409 if already answered). Lives
    entirely in Firestore, per the proposed database design — a one-off,
    variable-shape thread, not relational business data.
  - Frontend: `ApiClient.askQuestion`/`getMyQuestions`; `ask_screen.dart`
    calls the real endpoint instead of writing to Firestore directly.
  - Needed two Firestore composite indexes (`patientId`+`createdAt`,
    `specialty`+`createdAt` — Firestore requires one whenever an equality
    filter is combined with an orderBy on a different field); both
    created and live on `medigo-web-dev`.
  - Verified live end to end: asked a real question through the actual
    UI as the signed-in patient, confirmed it in Firestore directly, then
    exercised the full round trip via the API — list-mine, list-for-doctor,
    a doctor answering it, and the already-answered case correctly
    rejected with 409.
- **The doctor dashboard is wired to the real API**, all three tabs:
  - Backend: `GET /doctors/me` (the signed-in doctor's own profile —
    `me` has to be routed before `:id`, or it gets matched as an id);
    the doctor-side appointment listing now includes the patient's
    name; `PATCH /appointments/:id/cancel` now accepts either the
    patient or the treating doctor, checking ownership against whichever
    role actually made the call.
  - Frontend: `lib/doctor_dashboard_adapter.dart` translates
    Appointment/Question JSON into the legacy shapes
    `doctor_dashboard_screen.dart` and
    `doctor_appointment_details_screen.dart` already read (mirrors
    `doctor_adapter.dart`'s approach). All three tabs — bookings
    (`GET /appointments/doctor/me`), questions
    (`GET /questions/doctor/me` + answer), and the summary stat cards
    (`GET /dashboard/doctor/me`) — now call the real API instead of
    Firestore streams; mark-done/cancel call the real endpoints too.
  - **A real bug this caught**: Prisma's `Decimal` columns (`price`,
    `ratingAvg`, `totalEarnings`, ...) serialize as JSON **strings**, not
    numbers. Code that did `(value as num)` crashed live in the browser
    the first time real data flowed through the rating stat card — fixed
    by parsing defensively (`num.tryParse(value.toString())`) everywhere
    a Decimal-backed field is read on the frontend.
  - Verified live end to end, in order: registered a second test account
    as a doctor, signed in with it (same login screen — Firebase
    auth itself doesn't care about role), then temporarily pointed the
    app's entry point at the dashboard to reach it (there's no doctor
    sign-in UI yet — see "still open" below) and confirmed real data
    throughout: profile, booking count, a live booking marked done (and
    reflected in Postgres), and a live question answered (and reflected
    in Firestore), then reverted the temporary entry-point change.

- **The admin UI is wired to the real API.** The original app never had
  an admin panel at all (see the analysis doc's compliance matrix) — the
  backend's `AdminModule`/`DashboardModule` already existed from phase 1,
  but with nothing to drive them from the browser.
  - Frontend: `ApiClient.getAdminDashboard`/`getPendingDoctorRequests`/
    `bulkApproveDoctorRequests`/`bulkRejectDoctorRequests`; a new
    `admin_screen.dart` (stats grid, pending-requests list with
    checkboxes, a reason dialog for rejection, pull-to-refresh) reached at
    a new `/admin` named route in `main.dart` — on purpose with no link to
    it from the patient/doctor UI, same as most real admin panels.
  - Verified live end to end, through the actual UI: signed in as a
    seeded admin account, navigated to `/admin`, confirmed the real stats
    grid and two seeded pending Firestore `doctorRequests` render
    correctly; rejected one with a reason (disappeared from the list,
    pending count dropped, confirmed in Firestore: `status: 'rejected'`
    with the reason stored); bulk-approved the other (doctor count
    incremented, confirmed in Postgres: a new `User` row with
    `role: DOCTOR` was created for that applicant's `firebaseUid`, and no
    such row exists for the rejected applicant).

- **Real doctor sign-up/sign-in**, replacing the phone + "1234" OTP flow
  for this role too (mirrors the earlier patient-auth work), plus a new
  applicant-facing endpoint the admin-approval flow was missing:
  - Backend: a new `DoctorRequestsModule` — `POST /doctor-requests`
    (`@Public()`, same reasoning as `POST /users/register`: an applicant
    has no Postgres row yet) submits a real Firestore `doctorRequests`
    document tied to the signed-in Firebase account's verified uid and
    email, not anything the client claims; returns the existing pending
    request instead of duplicating one, blocks resubmission once already
    approved, and allows a fresh application after a rejection.
    `GET /doctor-requests/me` reports the applicant's own latest status.
    No composite index needed here — unlike `QuestionsModule`, it sorts
    the applicant's handful of requests in memory instead of adding
    `orderBy` to the Firestore query.
  - Frontend: `doctor_auth_screen.dart` (Firebase email/password sign-up/
    sign-in, mirroring `patient_auth_screen.dart`) replaces the
    phone/OTP doctor entry point in `main.dart`'s `HomeScreen`.
    `doctor_register_screen.dart` (the application form) now posts to
    the real API instead of writing to Firestore directly — the original
    photo/document upload fields are dropped here (base64 attachments
    risked Firestore's 1MiB document limit and don't fit a simple JSON
    POST), same kind of scope cut as the booking screen's placeholder
    time-slot picker. A shared `resolveFirebaseSignedInDestination()` in
    `main.dart` turns "there's a signed-in Firebase user" into "which
    screen should they land on" for both roles, used by `SplashScreen`,
    `DoctorAuthScreen` (right after sign-in), and `DoctorWaitingScreen`'s
    refresh button.
  - `doctor_profile_setup_screen.dart` (completing the clinic profile
    after approval) now calls the real `POST`/`PATCH /doctors/me` instead
    of writing to Firestore — mapped onto the backend's actual
    `DoctorProfile` fields (specialty/subSpecialty/bio/price/clinic
    address/the three service-offering flags); the richer legacy fields
    it still collects (bank transfer numbers, per-service prices,
    available-time slots, clinic/personal photos) aren't part of that
    model yet, so they're kept in the UI but not persisted.
  - Verified live end to end, through the actual UI: signed up a brand
    new doctor account, filled and submitted the application, landed on
    the waiting screen (confirmed in Firestore: a `doctorRequests` doc
    with the real `firebaseUid`); its "refresh status" button correctly
    reported "still pending" via the real API; approved it from the
    admin UI (confirmed in Postgres: a new `User` row, `role: DOCTOR`);
    signed in as that doctor — landed on the profile-setup screen, not
    the dashboard, since no profile exists yet; filled and saved it, and
    landed on the real dashboard with the saved data; reloaded the page
    and confirmed the session persisted straight to the dashboard.
    Confirmed in Postgres: a real `DoctorProfile` row with the submitted
    specialty/price/address/service flags, and `clinicLat`/`clinicLng`
    correctly geocoded from that address by the existing
    `GeocodingService`.

- **Responsive layouts for the remaining screens.** `lib/responsive.dart`'s
  `CenteredContent` (already used by `doctor_screen.dart` and
  `navigation.dart`) is now applied to every other reachable screen in the
  app — auth, registration/profile-setup forms, the doctor dashboard and
  its sub-screens, the admin panel, doctor details/booking/confirmation,
  clinic/appointments/ask-a-doctor, booking/question detail views, and the
  profile screen — so none of them stretch a phone-width column
  edge-to-edge on a wide monitor. A narrow form-style screen gets a
  tighter `maxWidth` (480-700) than a list-style one (the 860 default).
  Purely a layout change — no business logic, state, or navigation
  touched. Verified live: loaded a form-style screen
  (`doctor_register_screen.dart`, via a temporary `main.dart` `home:`
  override, reverted before committing) at both a 1400px desktop width
  (clearly centered with margins on both sides) and a 375px phone width
  (fills edge-to-edge as before); `flutter analyze` unchanged at 70
  pre-existing issues, 0 errors.

Still open: deployment — per the implementation plan.
