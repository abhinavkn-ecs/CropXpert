# 🌱 CropXpert - AI-Powered Agricultural Ecosystem

![CropXpert Banner](assets/icon.png)

**CropXpert** is a comprehensive, production-ready mobile application built with Flutter, designed to empower farmers and agricultural enthusiasts. It combines state-of-the-art Artificial Intelligence, Live Government Data, IoT Sensor Integration, and a Community Marketplace into a single, seamless platform.

---

## ✨ Key Features

### 🔍 1. AI Plant Health Scanner
Take a photo of any plant leaf, and CropXpert's multi-layered AI pipeline will instantly diagnose its health.
- **Premium AI Engine:** Powered by the dedicated **Plant.id API** for hyper-accurate disease detection, returning probability scores, biological/chemical treatments, and prevention strategies.
- **Fallback Engine:** Integrates free Hugging Face computer vision models as a secondary fallback.
- **Smart Analytics:** Flags plants with Green/Yellow/Red severity alerts based on confidence thresholds.

### 📡 2. IoT Hardware Integration (Bluetooth)
CropXpert connects directly to physical farm hardware via Bluetooth Classic.
- Connects to **NodeMCU / ESP32 / Arduino** equipped with HC-05 Bluetooth modules.
- Streams live **Soil Moisture** and **Temperature** metrics directly from the soil to the app in real-time.
- Features a dynamic, animated sensor dashboard.

### 📈 3. Live Mandi Prices (Agmarknet)
Farmers get access to real-time market prices to ensure they get the best value for their harvest.
- Directly integrated with the Indian Government's **data.gov.in (Agmarknet API)**.
- Pulls live, localized pricing data for various crops across different states and markets.

### 🛒 4. Community Marketplace
A built-in e-commerce platform where farmers can buy, sell, or trade goods.
- **Categorized Listings:** Separate tabs for Crops, Seeds, and Farm Equipment.
- **Firebase Backend:** Fully backed by Firebase Firestore for real-time listings and Firebase Storage for handling user image uploads.
- Secure, rule-based read/write access.

### 🌦 5. Weather & Dashboard Analytics
- Provides local weather forecasts using the **OpenWeather API**.
- A clean, modern UI built heavily around dynamic data streams and smooth animations.

### 📚 6. Research Portal & Knowledge Hub
A dedicated space for continuous learning and agricultural advancement.
- **Academic Access:** Aggregates research papers, modern farming techniques, and academic articles.
- **Localized Content:** AI-assisted translation and summarization of complex research into regional languages (like INR-localized responses).
- **Offline Mode:** Capability to read saved research and community guidelines without an internet connection.

### 💼 7. Agricultural Job Board & Labor Network
Connecting farm owners with skilled agricultural labor.
- **Labor Modules:** Farm owners can post job requirements, and laborers can seamlessly apply.
- **Role-Based Access Control (RBAC):** Distinct user roles (Farmer, Laborer, Researcher, Admin) with customized app experiences and Firebase Security Rules.

---

## 🛠 Tech Stack & Architecture

- **Frontend:** Flutter & Dart (Cross-platform Android/iOS)
- **Backend & Database:** Firebase (Firestore, Storage, Authentication)
- **AI Integrations:** Plant.id REST API, Hugging Face API, Gemini Vision (Legacy)
- **IoT Protocol:** Bluetooth Classic (`flutter_bluetooth_serial`)
- **State Management:** Reactive streams and FutureBuilders
- **Hardware Profile:** C++ (Arduino/NodeMCU Firmware)

---

## 🚀 Getting Started

### Prerequisites
1. Flutter SDK (`v3.19.0+`)
2. Android Studio / VS Code
3. Firebase Project (Configured with `google-services.json`)
4. Active API Keys (Plant.id, Agmarknet, Weather, Hugging Face)

### Installation
1. Clone the repository.
2. Run `flutter pub get` to install dependencies.
3. Create a `.env` file in the root directory and add your API keys:
   ```env
   # Plant.id — Dedicated Plant Disease API
   PLANT_ID_API_KEY=your_key_here

   # Hugging Face — Free plant disease model
   HF_API_KEY=your_key_here

   # Agmarknet — Live mandi price data
   AGMARKNET_API_KEY=your_key_here

   # OpenWeather
   WEATHER_API_KEY=your_key_here
   ```
4. Run the app using `flutter run`.

### Building for Production
To build a highly optimized, minified APK for Android devices:
```bash
flutter build apk --split-per-abi
```
*Note: This utilizes ProGuard/R8 rules to ensure Google ML Kit and TensorFlow dependencies compile properly during minification.*

---
*Built with ❤️ for modern agriculture.*