# Executive iOS App – Functional Requirements

> **Geonexis × VLCC** — Field executive management platform  
> Last updated: July 2026

## Status Legend

| Symbol | Meaning |
|--------|---------|
| ✅ | Implemented in current build |
| 🟡 | Partially implemented |
| ⏳ | Planned / not started |

---

## Executive App — Feature Catalog

| # | Module | Dashboard card | Status |
|---|--------|----------------|--------|
| 1 | **Face Recognition Login with Selfie Verification** | Start Work | ✅ |
| 2 | **Automatic Attendance (Check-in / Check-out)** | Start Work | ✅ |
| 3 | **Background GPS Tracking (every 30 minutes)** | Start Work | ✅ |
| 4 | **My Attendance (with filters)** | My Attendance | ✅ |
| 5 | **AI Meeting Assistant (Multilingual transcription)** | AI Meeting Assistant | ✅ |
| 6 | **Daily Task List** | Daily Task List | ⏳ |
| 7 | **Push Notifications** | Push Notifications | ⏳ |
| 8 | **Offline Mode with Auto Sync** | Cross-cutting (Start Work) | 🟡 |
| 9 | **Daily Work Summary** | Daily Work Summary | 🟡 |
| 10 | **Employee Profile** | Employee Profile | ✅ |
| 11 | **Help & Support** | Help & Support | ⏳ |

---

## 1. Face Recognition Login with Selfie Verification — ✅

| Requirement | Status | Notes |
|-------------|--------|-------|
| One-time face registration before field use | ✅ | `POST /api/v1/auth/enroll-face` |
| Live selfie compared to enrolled profile at check-in | ✅ | OpenCV face match on server |
| **"Face Authentication Failed."** on mismatch | ✅ | Backend message + iOS `FaceAuthErrorMapper` |
| Check-in blocked when verification fails | ✅ | |

**iOS:** `FaceEnrollmentView` · `ExecutiveStartWorkView` · `ExecutiveAttendanceViewModel`

---

## 2. Automatic Attendance (Check-in / Check-out) — ✅

| Requirement | Status | Notes |
|-------------|--------|-------|
| **Start Work** — selfie + GPS check-in | ✅ | One check-in per day |
| **End Work** — selfie + GPS check-out | ✅ | Compared to check-in selfie |
| Server-side timestamps and working hours | ✅ | `CheckIn` model |
| Manager visibility on web portal | ✅ | Executive track page |

**API:** `POST /api/v1/attendance/checkin` · `POST /api/v1/attendance/checkout` · `GET /api/v1/attendance/today`

---

## 3. Background GPS Tracking (every 30 minutes) — ✅

| Requirement | Status | Notes |
|-------------|--------|-------|
| GPS sample every **30 minutes** while checked in | ✅ | `WorkSessionLocationTracker` (1800s) |
| Latitude, longitude, timestamp, address | ✅ | `POST /api/v1/attendance/location` |
| Continues until check-out | ✅ | Stops when session ends |
| Background + locked screen | 🟡 | `UIBackgroundModes: location`; requires Always permission |
| Manager route / half-hour places | ✅ | Web + iOS manager track |

**iOS:** `WorkSessionLocationTracker` · `LocationTrackQueue`

---

## 4. My Attendance (with filters) — ✅

| Requirement | Status | Notes |
|-------------|--------|-------|
| Current month by default | ✅ | |
| Last **10 / 20 / 30** records | ✅ | Segmented picker |
| Previous month · custom date range | ✅ | |
| Date, check-in/out, hours, status, locations | ✅ | |

**API:** `GET /api/v1/attendance/history`

**iOS:** `ExecutiveMyAttendanceView` · `MyAttendanceViewModel`

---

## 5. AI Meeting Assistant (Multilingual transcription) — ✅

| Requirement | Status | Notes |
|-------------|--------|-------|
| Select customer → **Start Meeting** | ✅ | `GET /api/v1/customers` |
| Live speech-to-text | ✅ | Apple `Speech` framework on device |
| Multilingual detection | 🟡 | Device locale; server STT pipeline ⏳ |
| **End Meeting** → save transcript | ✅ | `POST /api/v1/meetings/{id}/complete` |
| Executive meeting history | ✅ | Meetings screen |
| Manager transcript viewer | ✅ | Web executive track page |

**API:** `POST /api/v1/meetings` · `GET /api/v1/manager/users/{id}/meetings` · `GET /api/v1/manager/meetings/{id}/transcript`

---

## 6. Daily Task List — ⏳

| Requirement | Status |
|-------------|--------|
| Manager-assigned tasks for the day | ⏳ |
| Mark complete with notes | ⏳ |
| Sync with manager dashboard | ⏳ |

**iOS:** `ExecutiveDailyTasksView` (placeholder)

---

## 7. Push Notifications — ⏳

| Requirement | Status |
|-------------|--------|
| Check-in / check-out reminders | ⏳ |
| Attendance confirmations | ⏳ |
| Missed GPS update alerts | ⏳ |
| APNs integration | ⏳ |

**iOS:** `ExecutiveNotificationsView` (placeholder)

---

## 8. Offline Mode with Auto Sync — 🟡

| Requirement | Status | Notes |
|-------------|--------|-------|
| Queue failed GPS updates on device | ✅ | `LocationTrackQueue` |
| Auto-sync when back online | ✅ | `flushPendingLocationQueue()` on load |
| Offline check-in / check-out with selfies | ⏳ | |
| Offline meeting transcript queue | ⏳ | |

---

## 9. Daily Work Summary — 🟡

| Requirement | Status | Notes |
|-------------|--------|-------|
| Today's check-in / check-out times | ✅ | `ExecutiveDailySummaryView` |
| Places and working hours | ✅ | |
| Distance travelled | ⏳ | |
| PDF / export | ⏳ | |

---

## 10. Employee Profile — ✅

| Requirement | Status | Notes |
|-------------|--------|-------|
| Name, email, role | ✅ | `ProfileView` |
| Logout | ✅ | `LogoutToolbar` |

---

## 11. Help & Support — ⏳

| Requirement | Status |
|-------------|--------|
| In-app guides and FAQs | ⏳ |
| Contact support | ⏳ |

**iOS:** `ExecutiveHelpSupportView` (placeholder)

---

# Manager Dashboard (Web)

| Area | Status |
|------|--------|
| Attendance monitoring (check-in/out, hours, places) | ✅ |
| Daily history + 30-day calendar | ✅ |
| Half-hour GPS route | ✅ |
| Meeting transcripts | ✅ |
| Monthly reports · live map | ⏳ |

---

# Security & Privacy

| Requirement | Status |
|-------------|--------|
| Face mandatory for check-in | ✅ |
| GPS only during work session | ✅ |
| One login/logout activity per day | ✅ |
| Encrypted HTTPS in production | 🟡 (HTTP on LAN dev) |
| Meeting audio not stored (transcript only) | ✅ |

---

# Key API Endpoints

| Method | Path | Module |
|--------|------|--------|
| `POST` | `/api/v1/auth/enroll-face` | Face registration |
| `POST` | `/api/v1/attendance/checkin` | Start Work |
| `POST` | `/api/v1/attendance/checkout` | Start Work |
| `POST` | `/api/v1/attendance/location` | GPS tracking |
| `GET` | `/api/v1/attendance/today` | Summary / Start Work |
| `GET` | `/api/v1/attendance/history` | My Attendance |
| `GET` | `/api/v1/customers` | Meetings |
| `POST` | `/api/v1/meetings` | Meetings |
| `POST` | `/api/v1/meetings/{id}/complete` | Meetings |
| `GET` | `/api/v1/manager/users/{id}/meetings` | Manager transcripts |
| `GET` | `/api/v1/manager/meetings/{id}/transcript` | Manager transcripts |

---

# Recommended Next Steps

1. **Daily Task List** — backend tasks API + executive UI  
2. **Push Notifications** — APNs + reminder rules  
3. **Daily Work Summary** — export + distance metrics  
4. **Help & Support** — FAQ content + support contact  
5. **Full offline check-in/out** — local selfie queue + sync  
6. **Server-side multilingual STT** — WebSocket + Whisper for meetings
