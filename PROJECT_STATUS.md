# CropXpert Project Status

## 🚀 Completed Features (Currently Working)

### 1. Flutter Mobile Application (MVP)
*   **Authentication & Security**: Email/Password login, Guest Mode fallback, User Profile management, Role-Based Access Control (Farmer, Expert, Buyer, Seller).
*   **AI Crop Diagnostics**: Dual-source scan (Camera/Gallery) for plant diseases using Gemini API fallback chain, presenting disease confidence and treatment steps.
*   **AI Smart Chatbot**: Conversational AI assistant with chat persistence, TTS/STT, dynamic prompts, and contextual awareness of current sensor data.
*   **Sensor Dashboard**: Real-time dashboard for Soil Moisture and Temperature, connecting via Bluetooth to physical nodes. Includes a history chart of readings.
*   **P2P Marketplace**: Platform to buy/sell crops and equipment, featuring search, categorizations, and role-based posting permissions.
*   **Labor Job Board**: System for Farmers to post jobs and Laborers to view/apply. Includes location, wages, and role-based access.
*   **Mandi Prices Tracker**: Real-time commodity prices with simulated historical trend charts and multi-category filters.
*   **Research Portal**: Hub for agricultural articles and guides.
*   **Multilingual Support**: Supports English, Hindi, and Malayalam via the `TranslationService`.
*   **Settings/Theme**: Full Light/Dark mode toggle and customizable preferences.

### 2. Arduino Firmware (`firmware/`)
*   **Sensor Integration**: Setup for DHT11 (Temp/Humidity) and Capacitive Soil Moisture sensors, mapped to standard 0-100% ranges.
*   **Bluetooth Comms**: HC-05 integration transmitting real-time sensor data in a structured JSON payload ready for the mobile app.

### 3. Firebase Backend & Functions (`functions/`)
*   **Firestore Security**: Complete `firestore.rules` and `storage.rules` establishing secure Role-Based Access.
*   **Cloud Functions**: Node.js automated background tasks, including:
    *   `cleanExpiredListings`: Daily Cron Job removing items older than 30 days.
    *   `mandiPriceScraper`: Daily Cron Job fetching latest prices from `data.gov.in`.

---

## ⏳ Next Phases (Pending Features)

### Phase 6: Advanced App Features
*   **Multi-Image Upload**: Expand the Marketplace to allow uploading up to 4 images per listing using a carousel.
*   **Offline TFLite Model**: Replace the placeholder `plant_disease_model.tflite` (15 bytes) with a fully trained model so crop scanning works entirely offline without internet.
*   **Mandi Price Alerts**: Allow farmers to set threshold-based push notifications when their crop prices hit a certain target.
*   **Complete Localization**: Finish populating the translation strings for Telugu (`te`) and Kannada (`kn`) which are currently only partially added.

### Phase 7: Production Python Microservices (`backend/`)
*   **Docker Containerization**: Containerize the FastAPI backend (`backend/` folder).
*   **Cloud Run Deployment**: Deploy the Python backend to Google Cloud Run to handle diagnostics and chat requests securely on the server instead of executing them client-side in the Flutter app.
*   **API Wiring**: Update Flutter HTTP services to point to the new Cloud Run endpoints rather than querying Gemini/HuggingFace directly from the mobile client.
