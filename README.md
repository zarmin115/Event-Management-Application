# 🎓 Everest University – Event Management Application

<p align="center">
  <strong>A Complete Flutter-Based University Event Management System</strong>
</p>

<p align="center">
  A digital platform designed to simplify university event discovery, student registrations, event administration, and participation management.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Flutter-Framework-02569B?logo=flutter&logoColor=white" />
  <img src="https://img.shields.io/badge/Dart-Language-0175C2?logo=dart&logoColor=white" />
  <img src="https://img.shields.io/badge/Firebase-Backend-FFCA28?logo=firebase&logoColor=black" />
  <img src="https://img.shields.io/badge/Firestore-Database-FF6F00?logo=firebase&logoColor=white" />
  <img src="https://img.shields.io/badge/Node.js-Email%20Backend-339933?logo=nodedotjs&logoColor=white" />
</p>

---

## 📌 Table of Contents

1. [Project Overview](#-project-overview)
2. [Project Objectives](#-project-objectives)
3. [Key Highlights](#-key-highlights)
4. [User Roles](#-user-roles)
5. [Student Features](#-student-features)
6. [Admin Features](#-admin-features)
7. [Event Registration Workflow](#-event-registration-workflow)
8. [Payment and Digital Pass System](#-payment-and-digital-pass-system)
9. [QR Code and Attendance Management](#-qr-code-and-attendance-management)
10. [Certificates and PDF Generation](#-certificates-and-pdf-generation)
11. [Email Notification System](#-email-notification-system)
12. [Technology Stack](#-technology-stack)
13. [Project Architecture](#-project-architecture)
14. [Firebase Database Structure](#-firebase-database-structure)
15. [Project Folder Structure](#-project-folder-structure)
16. [Installation and Setup](#-installation-and-setup)
17. [Firebase Configuration](#-firebase-configuration)
18. [Email Backend Setup](#-email-backend-setup)
19. [How to Run the Application](#-how-to-run-the-application)
20. [Design and UI](#-design-and-ui)
21. [Future Enhancements](#-future-enhancements)
22. [Security Considerations](#-security-considerations)
23. [Troubleshooting](#-troubleshooting)
24. [Author](#-author)

---

## 📖 Project Overview

**Everest University – Event Management Application** is a Flutter-based mobile and cross-platform application developed to manage university events digitally.

Universities organize different types of events throughout the academic year, such as cultural programs, technical competitions, sports activities, workshops, seminars, and academic events.

Managing these activities manually can create difficulties in student registration, event information management, payment tracking, attendance, and certificate distribution.

This application provides a centralized platform where students can explore events, register for activities, track their registration status, and access their digital event passes.

It also provides an administrative dashboard through which administrators can manage students, events, registrations, and cancellation requests.

The application uses **Firebase Authentication, Cloud Firestore, Firebase Storage, and a Node.js email backend** to support its functionality.

### Project Details

| Detail | Information |
|---|---|
| Project Name | Everest University Event Management Application |
| Project Type | University Academic Project |
| Application Framework | Flutter |
| Programming Language | Dart |
| Backend | Firebase and Node.js |
| Database | Cloud Firestore |
| Authentication | Firebase Authentication |
| File Storage | Firebase Storage |
| Email Service | Node.js, Express.js and Nodemailer |
| Application Theme | Maroon and Beige |
| Main Users | Students and Administrators |

---

## 🎯 Project Objectives

The main objectives of this project are:

- To provide a centralized platform for university events.
- To simplify student event registration.
- To reduce manual administrative work.
- To provide real-time access to event information.
- To maintain student and registration records digitally.
- To manage registration approvals and cancellation requests.
- To generate digital event passes and PDF documents.
- To simplify event attendance and participation management.
- To provide email notifications for important activities.

---

## ✨ Key Highlights

- Student registration and login.
- Separate student and admin dashboards.
- Firebase Authentication.
- Real-time event data through Cloud Firestore.
- Event categories and search functionality.
- Event registration and cancellation requests.
- Registration approval system.
- Event capacity management.
- Registration payment information.
- QR-based digital event passes.
- PDF receipt and entry-pass generation.
- Student profile management.
- Profile photo upload.
- Event participation and certificate management.
- Email notification backend.
- Event management through the admin dashboard.
- Student and registration management.
- Maroon and beige university-themed interface.

---

## 👥 User Roles

The application contains two main user roles.

### 1. Student

Students can:

- Create an account.
- Log in securely.
- View available university events.
- Search and filter events.
- View event details.
- Save or mark events of interest.
- Register for events.
- View registration status.
- Request event registration cancellation.
- Access their digital event passes.
- View registration and payment information.
- Manage their profile.
- Access available certificates and participation information.

### 2. Administrator

Administrators can:

- Log in through the admin account.
- Access the admin dashboard.
- View registered students.
- Manage university events.
- Add new events.
- Update event details.
- Delete events.
- View event registrations.
- Approve or reject registrations.
- Review cancellation requests.
- Approve cancellation requests.
- Manage registration statuses.
- Monitor event and student information.
- Access administrative records.

---

# 🎓 Student Features

## 1. Splash Screen

- Displays the university introduction.
- Uses a video-based splash screen.
- Automatically navigates to the login screen after the video finishes.
- Includes a loading state and error fallback.

## 2. Student Sign Up

New students can create an account using the registration form.

The registration form includes:

- Full Name
- Enrollment Number
- Gmail Address
- Phone Number
- Department
- Semester
- Password
- Confirm Password

### Registration Validation

The application validates:

- Required fields.
- Enrollment number length.
- Gmail address format.
- Ten-digit phone number.
- Department selection.
- Semester selection.
- Password requirements.
- Password confirmation.

The application also checks whether the enrollment number is already registered.

After successful registration:

- A Firebase Authentication account is created.
- Student information is saved in Cloud Firestore.
- The student can log in using the registered credentials.

## 3. Student Login

- Firebase Authentication-based login.
- Email and password authentication.
- Gmail address validation.
- Password visibility control.
- Login error handling.
- Separate navigation for students and administrators.

## 4. Forgot Password

Students can request password-reset assistance through the email backend.

The application validates the registered Gmail address and sends a request to the backend.

## 5. Student Dashboard

The student dashboard provides access to the main application features.

Students can explore available university events and access their registration and profile information.

## 6. Event Listing

The application displays university events with information such as:

- Event Name
- Event Category
- Event Date
- Event Time
- Venue
- Description
- Registration Fee
- Available Capacity
- Registered Count
- Event Image

Event information is retrieved from Firebase Firestore.

## 7. Event Categories

Events are organized into categories:

| Category | Description |
|---|---|
| Music | Music events and performances |
| Academic | Academic activities and seminars |
| Sports | Sports events and competitions |
| Cultural | Cultural programs and celebrations |
| Technical | Technical events and activities |

Students can select categories to find relevant events.

## 8. Search and Filtering

Students can search for events using the event search functionality.

Category filtering helps students find events according to their interests.

## 9. Event Details

Students can view detailed information about an event before registering.

Event information includes its title, date, time, venue, description, category, capacity, and registration fee.

## 10. Save and Interested Events

Students can use the available event-saving and interest features to keep track of events they want to explore.

## 11. Event Registration

Students can register for available university events.

The registration process includes:

- Selecting an event.
- Reviewing event information.
- Completing the registration flow.
- Providing the required registration and payment information.
- Submitting the registration request.
- Tracking its approval status.

### Registration Restrictions

The application includes registration validation to prevent:

- Duplicate registrations.
- Registrations when an event has reached its capacity.
- Registrations for events whose dates have already passed.

Registration is allowed on the event date itself and for future events, subject to availability and other validation rules.

## 12. Registration Status Tracking

Students can track their registration status.

Available workflow statuses include:

| Status | Meaning |
|---|---|
| Pending Approval | Registration is waiting for admin approval |
| Confirmed | Registration has been approved |
| Cancellation Pending | Cancellation request is waiting for admin review |
| Cancelled | Registration cancellation has been approved |

## 13. Cancellation Request

Students can request cancellation of an event registration.

The request is sent for administrative review.

The registration moves to **Cancellation Pending** until the administrator processes the request.

## 14. Student Profile

Students can access their profile information.

Profile details include:

- Student Name
- Enrollment Number
- Email Address
- Phone Number
- Department
- Semester
- Profile Photo

The application supports profile photo selection and Firebase Storage integration.

---

# 🛠️ Admin Features

The application provides a separate administrative dashboard.

## 1. Admin Authentication

- Administrator login through Firebase Authentication.
- Separate admin navigation.
- Admin dashboard access.
- Logout functionality.

## 2. Admin Dashboard

The dashboard retrieves information from the following Firestore collections:

- Students
- Events
- Registrations

Administrators can view and manage the university's event-related information.

## 3. Student Management

Administrators can view registered student records.

Student information includes:

- Student Name
- Enrollment Number
- Email
- Phone Number
- Department
- Semester

The dashboard includes student search functionality.

## 4. Event Management

Administrators can manage university events.

### Add Events

Administrators can add new events with details such as:

- Event Title
- Category
- Date
- Time
- Venue
- Description
- Capacity
- Registration Fee
- Event Image

### Update Events

Existing event information can be updated.

### Delete Events

Administrators can remove events from the event database.

## 5. Registration Management

Administrators can view student event registrations.

They can:

- Review pending registrations.
- Approve registrations.
- Reject registrations.
- View registration information.
- Monitor registration statuses.

## 6. Cancellation Management

Administrators can review cancellation requests.

The cancellation workflow is:

1. Student requests cancellation.
2. Registration status changes to Cancellation Pending.
3. Administrator reviews the request.
4. Administrator approves the cancellation.
5. Registration status changes to Cancelled.

## 7. Administrative Data Management

The admin dashboard retrieves and manages student, event, and registration records through Cloud Firestore.

---

# 🔄 Event Registration Workflow

The application follows an approval-based registration process.

```text
          STUDENT
             |
             v
       Select an Event
             |
             v
      Submit Registration
             |
             v
       Pending Approval
             |
             v
        ADMIN REVIEW
             |
       +-----+------+
       |            |
       v            v
    APPROVED      REJECTED
       |
       v
    CONFIRMED
       |
       v
  Digital Event Pass
```

### Cancellation Workflow

```text
       Student Requests
         Cancellation
              |
              v
     Cancellation Pending
              |
              v
        Admin Review
              |
              v
      Cancellation Approved
              |
              v
          Cancelled
```

---

# 💳 Payment and Digital Pass System

The application includes registration payment information and a digital pass workflow.

### Payment Information

- Registration fee is associated with each event.
- Payment-related information is maintained as part of the registration process.
- Registration records can include the selected payment method.
- Students can access their registration information.

### Digital Event Pass

The application uses QR-code functionality to support digital event passes.

The pass is associated with event registration information.

Students can access their event-pass information after the registration workflow permits it.

---

# 📱 QR Code and Attendance Management

The application integrates the `qr_flutter` package for QR-code generation.

The QR-code functionality supports digital event-pass generation.

The application also maintains event participation and attendance-related information through its registration workflow.

---

# 📄 Certificates and PDF Generation

The application integrates PDF-generation and printing packages.

### PDF Features

- PDF document generation.
- Digital registration receipt support.
- Event entry-pass PDF support.
- Printing and document preview support.

### Certificate Management

The application includes event participation and certificate-related functionality.

Participation information is associated with student event records.

Certificates can be generated for eligible participation records and include university and event-related information.

---

# 📧 Email Notification System

The project includes a separate Node.js email backend.

The backend uses:

- Node.js
- Express.js
- Nodemailer
- Firebase Admin SDK
- Gmail SMTP

### Email Functionality

The backend includes support for:

1. Email server health checking.
2. Gmail configuration testing.
3. Password-reset emails.
4. Registration-related email notifications.
5. Event-related notifications.
6. Firebase token verification.
7. Administrator authorization checks.

### Backend API Endpoints

| Method | Endpoint | Purpose |
|---|---|---|
| GET | `/` | Check whether the email server is running |
| GET | `/health` | Check email server and SMTP readiness |
| POST | `/test-email` | Send a test email |
| POST | `/send-password-reset` | Generate and send a password-reset email |
| POST | `/send-event-notification` | Send event-related notifications |
| POST | `/send-registration-notification` | Send registration-related notifications |

The backend uses Firebase Admin SDK to verify authentication tokens and perform authorized administrative operations.

---

# 💻 Technology Stack

## Frontend

| Technology | Purpose |
|---|---|
| Flutter | Cross-platform application development |
| Dart | Application programming language |
| Material Design | Application interface components |
| Google Fonts | Typography |
| Video Player | Splash-screen video |

## Backend and Database

| Technology | Purpose |
|---|---|
| Firebase Authentication | Student and administrator authentication |
| Cloud Firestore | Real-time application database |
| Firebase Storage | Profile and event image storage |
| Firebase Admin SDK | Backend authentication and database access |
| Node.js | Email backend runtime |
| Express.js | Backend API |
| Nodemailer | Email delivery |
| Gmail SMTP | Email service |

## Additional Packages

| Package | Purpose |
|---|---|
| `firebase_core` | Firebase initialization |
| `firebase_auth` | Authentication |
| `cloud_firestore` | Firestore database |
| `firebase_storage` | File storage |
| `http` | HTTP requests |
| `video_player` | Splash video playback |
| `google_fonts` | Custom fonts |
| `image_picker` | Image selection |
| `qr_flutter` | QR-code generation |
| `pdf` | PDF generation |
| `printing` | PDF preview and printing |
| `cupertino_icons` | Icon support |

---

# 🏗️ Project Architecture

The application follows a frontend and backend architecture.

```text
          EVEREST UNIVERSITY
          EVENT MANAGEMENT
                  |
        +---------+---------+
        |                   |
        v                   v
   STUDENT APP          ADMIN PANEL
        |                   |
        +---------+---------+
                  |
                  v
             FLUTTER APP
                  |
          +-------+-------+
          |               |
          v               v
    FIREBASE SERVICES   EMAIL API
          |               |
    +-----+------+        v
    |     |      |    NODE.JS
    |     |      |    EXPRESS
    v     v      v        |
   AUTH FIRESTORE STORAGE |
    |     |      |        v
    +-----+------+    NODEMAILER
                         |
                         v
                     GMAIL SMTP
```

---

# 🗄️ Firebase Database Structure

The application uses Cloud Firestore.

The main collections are:

## 1. `students`

Stores student profile information.

Example structure:

```json
{
  "uid": "firebase-user-id",
  "name": "Student Name",
  "enrollmentNo": "ENROLLMENT_NUMBER",
  "email": "student@gmail.com",
  "phone": "1234567890",
  "department": "BCA",
  "semester": "Semester 5",
  "createdAt": "server timestamp"
}
```

## 2. `events`

Stores university event information.

Example structure:

```json
{
  "title": "Annual Cultural Festival",
  "category": "Cultural",
  "date": "2027-01-10",
  "time": "10:00 AM",
  "venue": "University Campus",
  "description": "University cultural event",
  "capacity": 100,
  "registeredCount": 0,
  "registrationFee": 500,
  "image": ""
}
```

## 3. `registrations`

Stores student event registration information.

Registration records are used to manage:

- Student and event associations.
- Registration status.
- Payment information.
- Registration approval.
- Cancellation requests.
- Participation information.
- Certificate-related information.

The exact registration document fields depend on the registration workflow implemented in the application.

---

# 📁 Project Folder Structure

```text
Event-Management-Application/
│
├── android/
│
├── ios/
│
├── linux/
│
├── macos/
│
├── windows/
│
├── web/
│
├── assets/
│   ├── images/
│   │   ├── login_background.png
│   │   ├── music_event.jpeg
│   │   ├── academic_event.jpeg
│   │   ├── sports_event.jpeg
│   │   ├── cultural_event.jpeg
│   │   ├── technical_event.jpeg
│   │   ├── evercrest_hero_1.png
│   │   └── evercrest_hero_2.png
│   │
│   └── videos/
│       └── splash_video.mp4
│
├── lib/
│   ├── main.dart
│   ├── splash_Screen.dart
│   ├── login.dart
│   ├── signup.dart
│   ├── home.dart
│   ├── admin_home.dart
│   ├── firebase_options.dart
│   └── other application files
│
├── email_backend/
│   ├── server.js
│   ├── package.json
│   ├── package-lock.json
│   ├── firebase-service-account.json
│   └── .env
│
├── test/
│
├── pubspec.yaml
├── pubspec.lock
├── firebase.json
├── analysis_options.yaml
├── .gitignore
└── README.md
```

**Note:** The service-account JSON and `.env` files shown above are private local configuration files. They should not be committed to GitHub.

---

# ⚙️ Installation and Setup

Follow these steps to run the project locally.

## Prerequisites

Install the following tools:

- Flutter SDK
- Dart SDK (included with Flutter)
- Android Studio or Visual Studio Code
- Git
- Node.js and npm
- A Firebase project

### Check Flutter Installation

Open the terminal and execute:

```bash
flutter doctor
```

Check the installed Flutter version:

```bash
flutter --version
```

---

## 1. Clone the Repository

```bash
git clone https://github.com/zarmin115/Event-Management-Application.git
```

Open the project folder:

```bash
cd Event-Management-Application
```

## 2. Install Flutter Dependencies

```bash
flutter pub get
```

## 3. Configure Firebase

Create or select a Firebase project.

Enable:

- Firebase Authentication.
- Email/Password sign-in provider.
- Cloud Firestore.
- Firebase Storage.

Configure the Firebase applications for the platforms you want to run.

The project uses:

```dart
Firebase.initializeApp(
  options: DefaultFirebaseOptions.currentPlatform,
);
```

Firebase platform configuration is maintained through `lib/firebase_options.dart`.

**Important:** Configure the Firebase project's authentication settings, database rules, and storage rules before using the application.

## 4. Configure Email Backend

Open a separate terminal:

```bash
cd email_backend
```

Install the backend dependencies:

```bash
npm install
```

Create a local `.env` file in the `email_backend` directory.

Example configuration:

```env
GMAIL_USER=your-email@gmail.com
GMAIL_APP_PASSWORD=your-gmail-app-password

FIREBASE_SERVICE_ACCOUNT_PATH=./firebase-service-account.json

ADMIN_UIDS=your-firebase-admin-uid

PORT=3000
```

Add the Firebase Admin service-account JSON file locally at the configured path.

Replace the example values with your own private configuration.

**Never upload `.env`, Gmail App Passwords, or Firebase service-account credentials to GitHub.**

## 5. Start the Email Backend

From the `email_backend` directory:

```bash
node server.js
```

The server runs on port `3000` by default.

The root endpoint can be used to check whether the server is running.

```text
http://localhost:3000/
```

---

# ▶️ How to Run the Application

Open a new terminal in the main Flutter project directory.

Get the dependencies:

```bash
flutter pub get
```

Check available devices:

```bash
flutter devices
```

Run the application:

```bash
flutter run
```

To run on Chrome:

```bash
flutter run -d chrome
```

To build an Android APK:

```bash
flutter build apk --release
```

The generated APK is generally available at:

```text
build/app/outputs/flutter-apk/app-release.apk
```

---

# 🎨 Design and UI

The application follows a university-themed visual design.

### Color Palette

| Color | Hex Code | Usage |
|---|---|---|
| Primary Maroon | `#650914` | Buttons and primary elements |
| Dark Maroon | `#43000B` | Dark theme elements |
| Accent Maroon | `#9E1830` | Highlights and accents |
| Background Beige | `#F7EFE5` | Main background |
| Light Cream | `#FFF8F0` | Cards and surfaces |
| Gold | `#E6B566` | Decorative accents |

### UI Design Goals

- Consistent university branding.
- Easy navigation.
- Clear event information.
- Organized student and admin dashboards.
- Readable typography.
- Consistent colors and components.
- Responsive application layouts.

---

# 🚀 Future Enhancements

Possible future improvements include:

- Push notifications.
- Advanced event analytics.
- More detailed attendance reports.
- Automated certificate verification.
- Improved event recommendation features.
- Additional payment gateway integrations.
- Enhanced QR-based attendance verification.
- More advanced admin reporting.
- Additional accessibility improvements.

---

# 🔐 Security Considerations

Security is important because the application stores student information and registration records.

The following practices should be followed:

- Never publish Firebase service-account private keys.
- Never commit Gmail App Passwords.
- Keep `.env` files outside version control.
- Use Firebase Authentication for user authentication.
- Configure Firestore Security Rules.
- Configure Firebase Storage Security Rules.
- Verify Firebase ID tokens in backend requests.
- Restrict administrative operations to authorized administrators.
- Avoid storing user passwords directly in Firestore.
- Validate user input before saving information.

Firebase client configuration is not a replacement for database security rules. Access to student, event, and registration records must be controlled through appropriate Firebase Security Rules.

---

# 🧰 Troubleshooting

### 1. Flutter dependencies are not installing

Run:

```bash
flutter clean
flutter pub get
```

### 2. Firebase initialization error

Check:

- Firebase project configuration.
- `firebase_options.dart`.
- Enabled Firebase services.
- Internet connectivity.

### 3. Login or signup is not working

Check:

- Email/Password authentication is enabled.
- The account exists.
- Firebase configuration is correct.
- Internet connectivity is available.

### 4. Firestore data is not loading

Check:

- Firestore database is created.
- Firestore Security Rules.
- Internet connectivity.
- Firebase project configuration.

### 5. Email backend is not working

Check:

- Node.js is installed.
- Backend dependencies are installed.
- `.env` contains valid configuration.
- Firebase Admin service-account file exists.
- Gmail SMTP configuration is valid.
- Backend server is running on the expected port.

### 6. QR code or PDF is not displaying

Check:

- Flutter dependencies.
- Registration information.
- Device permissions and printing support where applicable.

---

# 👩‍💻 Author

**Developed by: Zarmin Shaikh**

GitHub: [@zarmin115](https://github.com/zarmin115)

Project Repository: [Everest University – Event Management Application](https://github.com/zarmin115/Event-Management-Application)

---

# 📜 License

This project is developed as an academic university project.

No formal open-source license has been specified. Please contact the author before redistributing or reusing the project.

---

<p align="center">
  <strong>EVEREST UNIVERSITY</strong>
  <br />
  Event Management Application
  <br />
  <em>Making University Events Easier to Discover, Manage and Experience.</em>
</p>
