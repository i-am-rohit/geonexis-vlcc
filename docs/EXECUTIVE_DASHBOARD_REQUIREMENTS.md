# Executive Dashboard – iOS App Requirements

> **Geonexis × VLCC** — Field executive management platform  
> Last updated: July 2026

## Status Legend

| Symbol | Meaning |
|--------|---------|
| ✅ | Implemented in current build |
| 🟡 | Partially implemented |
| ⏳ | Planned / not started |

---

## Executive Dashboard (iOS)

The executive home screen is evolving from a single attendance view into a **card-based dashboard**. Current build uses one consolidated **Executive Home** screen; the card layout below is the target UX.

---

## Dashboard Cards

### 1. My Attendance Card — ✅ Implemented (🟡 Leave/Holiday/Absent pending HR rules)

The **My Attendance** card allows executives to view their attendance history and working hours.

**Target features**

* ✅ Display the current month's attendance by default.
* ✅ Show attendance records in a scrollable list.
* ✅ Display the latest **10 attendance records** by default.
* ✅ Provide filters to view:
  * Last 10 records (Default)
  * Last 20 records
  * Last 30 records
* ✅ Include a **Date Range Filter** to view attendance for:
  * Previous Month
  * Current Month
  * Custom Date Range
* ✅ Each attendance record includes:
  * Date
  * Check-in Time
  * Check-out Time
  * Total Working Hours
  * Attendance Status (Present, Half Day, In Progress; Leave/Holiday/Absent planned)
  * Check-in Location
  * Check-out Location

**API:** `GET /api/v1/attendance/history?limit=10&from_date=YYYY-MM-DD&to_date=YYYY-MM-DD`

---

### 2. Meetings Card — ⏳ Future Release

The **Meetings** card is reserved for a future release.

**Future features**

* Upcoming Meetings
* Meeting Calendar
* Meeting Reminders
* Join Meeting
* Meeting History
* Meeting Notes
* Integration with Microsoft Teams / Google Meet / Zoom

**Scaffold only**

* 🟡 Placeholder screens (`MeetingView`, `MeetingHistoryView`, `CustomerListView`) exist in iOS; no live meeting flow yet.

---

### 3. Start Work Card — ✅ Implemented

The executive home uses a **Start Work** card (with **Meetings** and **My Attendance** as sibling cards).

#### Face registration (first login) — ✅

* ✅ First-time executives must complete **Face Registration** before using attendance.
* ✅ Registration selfie is stored server-side and used for future verification.
* ✅ API: `POST /api/v1/auth/enroll-face`

#### Check-in process — ✅

* ✅ Executive taps **Start Work**.
* ✅ Front camera opens (system camera picker).
* ✅ Selfie is captured and sent to the backend.
* ✅ **Face recognition** compares the selfie with the registered employee profile (OpenCV Haar + embedding similarity).
* ✅ If the face matches:
  * ✅ Attendance marked successfully.
  * ✅ GPS location captured (latitude & longitude).
  * ✅ Reverse-geocoded address stored as check-in place.
  * ✅ Check-in timestamp recorded.
  * ✅ Success reflected in UI (status updates to Checked In).
* ✅ If the face does not match:
  * ✅ Request rejected with face authentication failure message.
  * ✅ Check-in is not allowed.

#### During working hours — 🟡

* ✅ GPS location captured every **30 minutes** while checked in (iOS timer + `POST /api/v1/attendance/location`).
* ✅ Location trail sent to the **Manager Dashboard** (web + iOS manager).
* ✅ Half-hour route aggregation for manager route view.
* ✅ Tracking is **silent on the executive app** (not shown as a route map to the executive).
* ⏳ True **background** location when app is suspended.
* ⏳ Local queue + sync when connectivity returns (see Offline Mode).

#### Check-out process — ✅

* ✅ Executive taps **End Work**.
* ✅ Front camera selfie captured.
* ✅ Face compared against **today's check-in selfie** (not only enrolled profile).
* ✅ Current GPS location captured.
* ✅ Check-out timestamp recorded.
* ✅ Total working hours calculated.
* ✅ Data available on Manager Dashboard.
* 🟡 Dedicated **daily work summary** screen after check-out (data exists; summary UI/export not built).

---

# Additional Features

## Live Location Tracking — 🟡

* 🟡 GPS samples every 30 minutes during check-in (not continuous live stream).
* ✅ Manager web: executive profile → last 30 days → per-day track (timeline, check-ins, half-hour places).
* ✅ Manager can close an open check-in remotely.
* ⏳ Near real-time live map.
* ⏳ Total distance travelled.
* ⏳ “Executives currently online” presence.

## Offline Mode — ⏳

* ⏳ Check-in / check-out without internet.
* ⏳ Secure on-device queue for selfies, attendance, and location updates.
* ⏳ Automatic sync when connectivity is restored.

## Push Notifications — ⏳

### Executive notifications

* ⏳ Reminder to check in at the beginning of the workday.
* ⏳ Reminder to check out before leaving.
* ⏳ Alert if scheduled GPS updates are not being received.
* ⏳ Confirmation after successful check-in and check-out.

### Manager notifications

* ⏳ Missed check-in alerts.
* ⏳ Missed check-out alerts.
* ⏳ Executive offline for an extended period.
* ⏳ Face authentication failure alerts.
* ⏳ Missed location update alerts.

## Selfie Verification — ✅

* ✅ Selfies required at check-in and check-out.
* ✅ Face verification on check-in (vs enrolled face).
* ✅ Face verification on check-out (vs check-in selfie).
* ✅ Selfies stored server-side for audit (`checkins` + `uploads/faces/`).
* ✅ Attendance blocked when verification fails.

## Battery Optimization — ⏳

* 🟡 Fixed 30-minute interval while checked in (no movement-based tuning yet).
* ⏳ Adjust frequency based on movement / stationary state.
* ⏳ iOS background location best-practice compliance review.

## Daily Work Summary — 🟡

Generate a daily work report after check-out containing:

| Field | Status |
|-------|--------|
| Executive Name | ✅ |
| Employee ID | ✅ |
| Date | ✅ |
| Check-in Time | ✅ |
| Check-out Time | ✅ |
| Total Working Hours | ✅ |
| Attendance Status | 🟡 (checked-in/out only; no Leave/Holiday) |
| Total Distance Travelled | ⏳ |
| Number of GPS Updates | 🟡 (available in manager track API) |
| Locations Visited | 🟡 (half-hour places on manager view) |
| First Check-in Location | ✅ |
| Last Check-out Location | ✅ |
| Face Verification Status | 🟡 (enforced; not shown as explicit badge in UI) |

**Availability**

* 🟡 Executive: today’s row on home screen only.
* ✅ Manager: per-executive, per-date track page (web).
* ⏳ PDF / Excel export.

---

# Manager Dashboard Features (Web Portal)

Managers and super admins use the **React web portal** (`web/`). iOS also includes a basic manager executive list.

## Attendance Monitoring — 🟡

| Feature | Status |
|---------|--------|
| Live attendance status (checked in / out) | ✅ |
| Present / Absent / Late employees | ⏳ |
| Check-in time | ✅ |
| Check-out time | ✅ |
| Working hours | ✅ |
| Attendance history | ✅ (30-day calendar + date detail) |
| Face verification status | 🟡 (enforced server-side; not displayed in UI) |

## Live Executive Tracking — 🟡

| Feature | Status |
|---------|--------|
| Per-day activity timeline | ✅ |
| Check-in / check-out places | ✅ |
| Half-hour route places | ✅ |
| Date filter (pick any day in last 30 days) | ✅ |
| Current GPS location (live map) | ⏳ |
| Route history map | ⏳ |
| Distance travelled | ⏳ |
| Executives currently online | ⏳ |

## Account Management — ✅

| Feature | Status |
|---------|--------|
| Create executive accounts | ✅ |
| Create manager accounts (super admin only) | ✅ |
| Edit / deactivate accounts | ✅ |
| Delete accounts | ✅ (from executive profile page) |
| Close executive check-in | ✅ |

## Analytics — ⏳

* ⏳ Daily / weekly / monthly attendance summaries
* ⏳ Total working hours aggregates
* ⏳ Average login / logout time
* ⏳ Productivity metrics
* ⏳ Missed attendance reports

## Notifications — ⏳

* ⏳ Missed check-ins / check-outs
* ⏳ Face verification failures
* ⏳ Offline executives
* ⏳ GPS update failures

---

# Platform & Integration Notes

## Authentication — ✅

| Role | iOS | Web |
|------|-----|-----|
| Executive | ✅ Email/password | — |
| Manager | ✅ Email/password | ✅ Email/password |
| Super Admin | ✅ Email/password | ✅ Email/password |

**Dev seed accounts** (`backend/app/database/seed.py`):

| Role | Email | Password |
|------|-------|----------|
| Super Admin | `admin@geonexis.local` | `Admin@123` |
| Manager | `manager@geonexis.local` | `Manager@123` |
| Executive | `executive@geonexis.local` | `Executive@123` |

## Key API Endpoints (implemented)

| Method | Path | Description |
|--------|------|-------------|
| `POST` | `/api/v1/auth/login` | Login |
| `POST` | `/api/v1/auth/enroll-face` | Executive face registration |
| `GET` | `/api/v1/attendance/today` | Today's attendance |
| `GET` | `/api/v1/attendance/history` | Attendance history with filters |
| `POST` | `/api/v1/attendance/checkin` | Start work (selfie + GPS) |
| `POST` | `/api/v1/attendance/checkout` | End work (selfie + GPS) |
| `POST` | `/api/v1/attendance/location` | 30-min location ping |
| `GET` | `/api/v1/manager/executives` | Executive roster |
| `GET` | `/api/v1/manager/users/{id}/activity-summary` | Last 30 days summary |
| `GET` | `/api/v1/manager/users/{id}/track` | Per-day track detail |
| `POST` | `/api/v1/manager/users` | Create user |
| `POST` | `/api/v1/manager/users/{id}/close-checkin` | Manager close check-in |

## iOS networking — ✅

* ✅ Bonjour discovery (`_geonexis._tcp`) for automatic backend detection on LAN.
* ✅ Fallback LAN hosts + cached last-known URL.

---

# Recommended Next Implementation Order

1. ~~**My Attendance card** — history API + iOS list with 10/20/30 and month filters.~~ ✅
2. **Daily work summary** — post check-out modal on iOS + manager export.
4. **Offline queue** — local persistence + sync.
5. **Push notifications** — APNs + manager alert rules.
6. **Live map tracking** — manager map view with latest GPS.
7. **Analytics** — aggregated attendance reports on web.
8. **Meetings module** — STT + AI summary pipeline.

---

# Future Enhancements

* Geofencing for office and client locations.
* QR Code or NFC-based attendance.
* Leave Management.
* Expense and Travel Claim Management.
* Task Assignment and Tracking.
* Client Visit Logging.
* Route Optimization.
* AI-based attendance anomaly detection.
* AI-powered productivity insights.
* Voice-based check-in.
* Apple Watch support.
* Emergency SOS button.
* Integration with HRMS, ERP, CRM, and Payroll systems.
* Upgrade face engine from OpenCV Haar to InsightFace / on-device Vision for higher accuracy.
