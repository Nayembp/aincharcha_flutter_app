# Aincharcha App Project Rules & Memory Context

## Project Architecture & Business Model
- **Project Name:** Aincharcha App (EdTech Platform for Bar Council & Departmental Exams)
- **Target Scale:** 10,000 - 30,000+ Concurrent Live Exam Students
- **Tech Stack:** Laravel 10+ (Upgrading to 13 + Octane/FrankenPHP), MySQL 8, Redis (Leaderboard & Caching), Cloudflare R2 (Audio/PDFs), Flutter Mobile App.
- **Companion Mobile App Repository:** `../Aincharcha Flutter` (Package: `com.aincharcha.app`)

## Safety Guidelines
1. **Never Drop Existing Tables:** All schema updates must be 100% non-destructive.
2. **5,000+ MCQs Integrity:** Never modify existing `questions` schema structure without backward compatibility (`hasManyThrough`).
3. **Play Store Identity:** Preserve exact App ID, Package Name (`com.aincharcha.app`), and Keystore.
4. **Single-Device Security Policy:** A student can only be logged in on one device at a time. Token and `device_uuid` are strictly enforced. Mismatched device sends HTTP 401 with error code `DEVICE_MISMATCH`.

## Master Plan & Audit References
- Main Implementation Blueprint: [.agents/MASTER_IMPLEMENTATION_PLAN.md](file:///f:/Laravel%20Projects/My%20Projects/Aincharcha%20Web/.agents/MASTER_IMPLEMENTATION_PLAN.md)
- Complete Codebase Audit Report: [.agents/CODEBASE_AUDIT_REPORT.md](file:///f:/Laravel%20Projects/My%20Projects/Aincharcha%20Web/.agents/CODEBASE_AUDIT_REPORT.md)
- Mobile API Specification: [.agents/MOBILE_API_SPECIFICATION.md](file:///f:/Laravel%20Projects/My%20Projects/Aincharcha%20Web/.agents/MOBILE_API_SPECIFICATION.md)

## Mobile App & Backend Communication Protocol
1. **Base URL Resolution:**
   - Desktop / Flutter Web: `http://localhost:8000/api/v1`
   - Android Emulator: `http://10.0.2.2:8000/api/v1`
   - Physical Device (LAN/WiFi): `http://<LAN_IP>:8000/api/v1` (Dynamic host detection implemented in `ApiEndpoints.dart`).
   - Production API: Configured in environment variables.
2. **Mandatory Request Headers:**
   - `Accept: application/json`
   - `Authorization: Bearer <sanctum_token>`
   - `X-Device-UUID: <unique_device_identifier>`
3. **Two-Tier Learning Architecture:**
   - **Tier A (Base/Free App Hub):** All registered students (without batch enrollment) have instant access to 10 core modules synced with web `/dashboard`:
     1. আইনের ধারা ও সূচি (Suci)
     2. MCQ অনুশীলন (Self Practice)
     3. মডেল টেস্ট হাব (Model Tests)
     4. পার্থক্য সমূহ (Comparisons)
     5. টিকা সমূহ (Tikas)
     6. রচনামূলক প্রশ্ন (Broad Questions)
     7. অডিও লেকচার (Audio Lectures)
     8. আমার অগ্রগতি (Progress Tracking)
     9. প্রশ্ন আর্কাইভ (Exam Archive)
     10. লাইভ রুটিন (Live Exam Routine)
   - **Tier B (Enrolled Batch LMS Workspace):** Access to enrolled teacher batches (`/batches/{batch}/workspace`):
     - Active Live Zoom card at top (pulsating indicator, 1-tap join).
     - 4-Button single-row quick grid: মেরিট লিস্ট (Merit List), পরীক্ষা (Exams), হ্যান্ড নোটস (Hand Notes), রেকর্ড ক্লাস (Recorded Classes).
     - Exams Tab: Live exams, MCQ history with student scores & batch rank, Written exams with model answer guidance and multi-photo answer script submission.
4. **Offline Synchronization Engine (`/api/v1/sync/bundle`):**
   - High-speed local caching using `SharedPreferences` on the mobile device.
   - Serves subjects, chapters, 200 suci clauses, 100 tikas, 60 comparisons, 60 broad questions, and 150 practice MCQs.
   - Students read and practice with 0ms load time even without internet. Auto-syncs silently in background when internet reconnects.
5. **Standardized Dialog System:**
   - Success: Green checkmark with centered "ঠিক আছে" (OK) button.
   - Error: Red exclamation alert.
   - Teacher Join CTA: Bottom-sheet modal with helpline `01742201187` and 1-tap Phone Call and WhatsApp triggers.

## Feature Completion & Anti-Duplication Protocol
1. **Mandatory Checkpoint:** When any feature or sub-item is completed, immediately update `MASTER_IMPLEMENTATION_PLAN.md`.
2. **Mark Completion:** Change `[ ]` to `[x]` for the completed task in the plan checklist.
3. **Log Success:** Add a success comment and timestamp entry under the `Change Log & Revision Notes` section detailing what was implemented.
4. **Pre-Task Check:** Before starting any new development task, ALWAYS read `MASTER_IMPLEMENTATION_PLAN.md` to verify current status and avoid duplicating previously built features.

## Compact Layout & Clean Visual Density Protocol
1. **High Visual Density & Cleanliness:** Always maintain compact, space-efficient layouts with smaller typography (`small`, `0.75rem - 0.85rem`), tight padding (`p-2 p-md-3`, `gap-2`), and zero bloated empty space.
2. **Desktop Single-Row Grids:** Present related cards/widgets side-by-side in a single row on desktop screens (e.g. 4 management cards in 1 row: `col-12 col-sm-6 col-xl-3`) rather than large sprawling 2-column or multi-row layouts.
3. **Concise Copy:** Use concise labels, compact pill buttons, and scannable visual indicators to keep the UI looking state-of-the-art and executive-grade.

## Permanent Memory Context: App vs Batch Architecture & Monetization
1. **"অ্যাপ" (App Data Definition):**
   - All global platform content created and entered by Admin across modules: আইনের ধারা (Clauses/Suchi), এমসিকিউ (MCQs), টিকা (Tikas), পার্থক্য (Comparisons), রচনামূলক প্রশ্ন (Broad Questions), এবং কেন্দ্রীয় পরীক্ষা (Central Exams/Model Tests).
   - Whenever "অ্যাপের পরীক্ষা", "অ্যাপের এমসিকিউ", বা "অ্যাপের ধারা" বলা হয়, তা এই অ্যাডমিন এন্ট্রি করা গ্লোবাল কনটেন্টকেই নির্দেশ করে।
2. **"ব্যাচ" (Batch Data Definition):**
   - Private LMS content created specifically by an individual Teacher for their enrolled batch students: ব্যাচের পরীক্ষা, ব্যাচের এমসিকিউ, হ্যান্ড নোটস, লাইভ জুম ক্লাস লিংক, রেকর্ড ক্লাস লিংক।
   - শুধুমাত্র সংশ্লিষ্ট টিচারের ব্যাচে সক্রিয়ভাবে ভর্তি হওয়া স্টুডেন্টরাই এই কনটেন্ট পাবে।
3. **Mobile App Audience (Student Panel Only):**
   - মোবাইল অ্যাপটি শুধুমাত্র **স্টুডেন্ট প্যানেলের** জন্য ডেডিকেটেড।
   - রাউট ও অ্যাক্সেস কন্ট্রোল কঠোরভাবে স্টুডেন্ট পারমিশন যাচাই করবে এবং অনুমোদনহীন অ্যাক্সেস ব্লক করবে।
4. **বিলিং, প্ল্যাটফর্ম চার্জ & সাবস্ক্রিপশন নীতি:**
   - **টিচার প্ল্যাটফর্ম চার্জ:** অ্যাডমিন সেটিংসে On/Off টগল + মাসিক ফি (৳৩০০)। চালু থাকলে টিচারের ওয়ালেট থেকে কাটা হবে।
   - **স্টুডেন্ট ব্যাচ প্ল্যাটফর্ম চার্জ:** অ্যাডমিন সেটিংসে On/Off টগল + মাসিক ফি (৳৫০) + গ্রেস পিরিয়ড। এটি টিচারের কোর্স ফি নয় (টিচারের ফি আলাদা)।
   - **স্টুডেন্ট সাবস্ক্রিপশন প্যাকেজ (`admin/plans`):** `waive_platform_charge` টগল (0 = শুধুমাত্র অ্যাপ স্টাডি, 1 = অ্যাপ স্টাডি + ব্যাচ প্ল্যাটফর্ম ফ্রি)।
   - **ফ্রি প্রিভিউ বনাম প্যাকেজ আনলক ওয়াল:** অ্যাপ প্রিমিয়াম এনফোর্সড থাকলে ফ্রি স্টুডেন্টরা প্রতিটি মডিউলে প্রথম ১৫টি ডাটা ফ্রিতে পড়তে পারবে; এরপর "প্যাকেজ কিনুন" কার্ড আসবে এবং ওয়ালেট দিয়ে তাত্ক্ষণিক কেনা যাবে।
   - **সেন্ট্রাল অ্যাক্সেস সার্ভিস:** `app/Services/PlatformAccessService.php` হলো কেন্দ্রীয় সিঙ্গেল সোর্স অব ট্রুথ।
   - **পুশ নোটিফিকেশন ইঞ্জিন:** `app/Services/PushNotificationService.php` ব্যাকগ্রাউন্ড বা অ্যাপ বন্ধ থাকলেও মোবাইলে ইনস্ট্যান্ট নোটিফিকেশন পুশ করে।

## Senior Engineer Autonomous Execution & Minimal Terminal Protocol
1. **Autonomous Execution:** Pre-granted full autonomy across all modules and workflows. Never pause to ask for routine permissions.
2. **Strict Minimal Terminal Policy:** Always use direct file inspection and editing tools (`view_file`, `replace_file_content`, `grep_search`, `write_to_file`). Never use terminal commands for reading files, finding text, checking directory trees, or basic sanity checks. Reserve shell execution solely for binary compilation and explicit long-running background servers.



