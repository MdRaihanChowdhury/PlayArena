# PlayArena ⚽

**PlayArena** is a Flutter-based sports turf booking and match management application. It connects players with available sports turfs and provides features for booking, organizing matches, and managing tournaments.

## Features

### Player
- Register and login
- Explore and search available turfs
- Filter turfs by sport
- View turf details and location on Google Maps
- Book available time slots
- Create and join public or private matches
- Join private matches using room codes
- Manage teams and match results
- Create and join tournaments
- View match history, statistics, and leaderboard
- Receive booking and match notifications
- Manage profile and profile picture

### Turf Owner
- Register as a turf owner
- Add and manage turf listings
- Upload turf images
- Set available time slots
- Manage player bookings
- Confirm or reject booking requests
- Receive booking notifications

### Admin
- Manage turf approval requests
- Approve or reject submitted turfs
- Manage turf owner account requests

## Technologies Used

- **Frontend:** Flutter, Dart
- **UI:** Material UI
- **Backend:** Firebase
- **Authentication:** Firebase Authentication
- **Database:** Cloud Firestore
- **Image Hosting:** Cloudinary
- **Navigation:** GoRouter
- **State Management:** Riverpod
- **Location:** Google Maps links
- **Additional Packages:** Image Picker, URL Launcher

## Screenshots

<!-- Add application screenshots here -->

## Getting Started

### Prerequisites
- Flutter SDK
- Dart SDK
- Android Studio
- Firebase project

### Installation

1. Clone the repository:

   ```bash
   git clone https://github.com/MdRaihanChowdhury/PlayArena.git
   ```

2. Open the project directory:

   ```bash
   cd PlayArena
   ```

3. Install dependencies:

   ```bash
   flutter pub get
   ```

4. Configure Firebase for your environment and ensure the required Firebase configuration files are present.

5. Run the application:

   ```bash
   flutter run
   ```

## Download APK

The release APK is available in the repository:

[`release/PlayArena.apk`](release/PlayArena.apk)

Download it and install it on an Android device.

## Project Structure

```text
PlayArena/
├── android/
├── assets/
├── docs/
├── lib/
│   ├── app/
│   └── features/
│       ├── admin_dashboard/
│       ├── auth/
│       ├── booking/
│       ├── home/
│       ├── leaderboard/
│       ├── matches/
│       ├── notifications/
│       ├── owner_dashboard/
│       ├── player_shell/
│       ├── tournaments/
│       └── turf/
├── release/
│   └── PlayArena.apk
├── pubspec.yaml
└── README.md
```

## Academic Project

Developed as a university project for the **Department of Computer Science and Engineering, BRAC University**.

**Developer:** Md. Raihan Chowdhury

---

*PlayArena — Book your turf, build your team, and play together.*