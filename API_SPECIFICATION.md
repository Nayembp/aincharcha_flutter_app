# Aincharcha Mobile API Reference Specification

## Base Configuration
- **Base Endpoint:** `/api/v1`
- **Default Headers:**
  - `Accept: application/json`
  - `Authorization: Bearer <sanctum_token>`
  - `X-Device-UUID: <device_uuid>`

## Endpoint Registry

### Auth Endpoints
| Method | Endpoint | Description |
| :--- | :--- | :--- |
| `POST` | `/api/v1/auth/register` | Register student (name, phone, password, device_uuid). Email is optional. |
| `POST` | `/api/v1/auth/login` | Login with phone/email and password + device_uuid. |
| `GET` | `/api/v1/auth/user` | Fetch authenticated user profile and wallet balance. |
| `POST` | `/api/v1/auth/logout` | Revoke Sanctum access token. |
| `POST` | `/api/v1/auth/update-profile` | Update student name, email, phone. |
| `POST` | `/api/v1/auth/update-fcm-token` | Update Firebase Cloud Messaging token. |
| `POST` | `/api/v1/auth/reset-password` | Change user password. |

### Dashboard & Batches
| Method | Endpoint | Description |
| :--- | :--- | :--- |
| `GET` | `/api/v1/student/dashboard` | Main dashboard payload (user, wallet, enrolled batches, live zoom, live exams, teachers, stats). |
| `GET` | `/api/v1/student/my-batches` | List of enrolled batches with payment and teacher status. |
| `GET` | `/api/v1/batches/browse` | Browse all public batches open for admission. |
| `POST` | `/api/v1/batches/{batch}/enroll` | Submit batch admission with transaction ID and screenshot. |
| `GET` | `/api/v1/batches/{batch}/workspace` | Complete Batch LMS Workspace (Zoom, Merit list, Exams, Hand notes, Recorded classes). |
| `GET` | `/api/v1/teachers` | List of platform teachers and their batches. |

### Batch Exams & Leaderboard
| Method | Endpoint | Description |
| :--- | :--- | :--- |
| `GET` | `/api/v1/batches/{batch}/exams` | List of MCQ & Written exams for a batch. |
| `GET` | `/api/v1/batches/{batch}/exams/{exam}/start` | Fetch exam questions for taking the test. |
| `POST` | `/api/v1/batches/{batch}/exams/{exam}/submit-mcq` | Submit student MCQ answers. Returns score & merit rank. |
| `POST` | `/api/v1/batches/{batch}/exams/{exam}/submit-written` | Upload handwritten answer paper photos (multipart). |
| `GET` | `/api/v1/batches/{batch}/exams/{exam}/result` | View detailed exam result breakdown. |
| `GET` | `/api/v1/batches/{batch}/exams/{exam}/merit-list` | View individual exam merit leaderboard. |
| `GET` | `/api/v1/batches/{batch}/merit-list` | Batch cumulative leaderboard. |

### Study Modules & Offline Sync
| Method | Endpoint | Description |
| :--- | :--- | :--- |
| `GET` | `/api/v1/sync/bundle` | Full offline bundle (subjects, chapters, suci, tikas, comparisons, questions, MCQs). |
| `GET` | `/api/v1/study/suci` | Suci & legal clauses. |
| `GET` | `/api/v1/study/tikas` | Legal tikas and notes. |
| `GET` | `/api/v1/study/comparisons` | Legal comparisons. |
| `GET` | `/api/v1/study/broad-questions` | Analytical broad questions & guidance. |
| `GET` | `/api/v1/practice/mcqs` | MCQ self-practice bank. |

### Wallet
| Method | Endpoint | Description |
| :--- | :--- | :--- |
| `GET` | `/api/v1/wallet/status` | Current balance, ledger, deposit accounts. |
| `POST` | `/api/v1/wallet/recharge` | Submit recharge request (bKash/Nagad/Bank/Rocket). |