# Aincharcha Mobile App - Complete AI Memory Blueprint

## 1. Context & Purpose
This Flutter application is the official student mobile & web client for the **Aincharcha** EdTech ecosystem. The backend is located adjacent to this folder in `../Aincharcha Web` (Laravel 10+).

## 2. Fast AI Orientation (Read Before Coding)
- **Package Name:** `com.aincharcha.app`
- **State Management:** `Provider` (`AuthProvider`, `BatchProvider`, `ExamProvider`, `DownloadProvider`, `ThemeProvider`).
- **Networking:** `Dio` in `lib/core/api/api_client.dart`.
- **Dynamic API Host:** `lib/core/api/api_endpoints.dart` dynamically switches between `localhost:8000` (browser/desktop), `10.0.2.2:8000` (Android emulator), and LAN IP (physical devices).
- **Offline Sync:** `lib/core/services/offline_sync_service.dart` caches subjects, chapters, suci, tikas, comparisons, broad questions, and practice MCQs in `SharedPreferences`.
- **UI Design System:** Glassmorphic modern dark/light theme, Hind Siliguri typography, single-row responsive desktop grids, high density.

## 3. Directory Layout
```
lib/
├── core/
│   ├── api/        -> ApiClient (Dio), ApiEndpoints
│   ├── services/   -> DeviceService, OfflineSyncService, DownloadService, StorageService
│   ├── theme/      -> AppColors, AppTheme (Light & Dark)
│   ├── utils/      -> BnFormatter (Bengali numbers & dates)
│   └── widgets/    -> AppDialog (Unified modal system)
├── models/         -> UserModel, BatchModel, ExamModel, QuestionModel, DownloadItem
├── providers/      -> AuthProvider, BatchProvider, ExamProvider, DownloadProvider, ThemeProvider
├── screens/
│   ├── auth/       -> Login, Register (no email, math challenge), ForgotPassword
│   ├── batches/    -> BatchWorkspaceScreen (Live Zoom, 4 cards, merit list, exams), MyBatches, BrowseBatches
│   ├── exams/      -> ExamsHubScreen, McqExamScreen, WrittenExamScreen, ExamResultScreen
│   ├── home/       -> HomeScreen (Offline sync bar, live exam alert, enrolled batches, 10 study cards, teachers list, teacher CTA)
│   ├── library/    -> LibraryScreen (Online & offline downloaded PDFs)
│   ├── profile/    -> ProfileScreen, WalletRechargeScreen
│   └── study/      -> SuchiScreen, TikasScreen, ComparisonsScreen, BroadQuestionsScreen, PracticeMcqsScreen
├── widgets/        -> AppTopBar (Centered logo), AppSidebarDrawer
└── main.dart       -> MultiProvider setup, theme init, offline sync boot
```

## 4. Cross-System References
- Laravel Backend: `../Aincharcha Web`
- Backend API Specification: `../Aincharcha Web/.agents/MOBILE_API_SPECIFICATION.md`
- Master Implementation Plan: `../Aincharcha Web/.agents/MASTER_IMPLEMENTATION_PLAN.md`