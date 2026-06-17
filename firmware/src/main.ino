#include "sensors.h"
#include "bluetooth.h"

// Delay between readings (milliseconds)
const unsigned long READING_INTERVAL = 5000; 
unsigned long lastReadingTime = 0;

void setup() {
  setupBluetooth();
  setupSensors();
  
  Serial.println("Starting sensor loop...");
}

void loop() {
  unsigned long currentMillis = millis();
  
  if (currentMillis - lastReadingTime >= READING_INTERVAL) {
    lastReadingTime = currentMillis;
    
    // 1. Read all sensors
    float moisture = readMoisturePercentage();
    float temp = readTemperature();
    float ph = readPH();
    float battery = readBatteryPercentage();
    
    // 2. Validate readings (Optional: filter out bad readings)
    // If temp is -999.0, it means DHT11 failed to read
    if (temp == -999.0) {
      Serial.println("Warning: Failed to read from DHT sensor!");
      // We can still send moisture and pH, just send a default/error temp or the last known good temp
      temp = 0.0; 
    }
    
    // 3. Send over Bluetooth to the Flutter app
    sendSensorData(moisture, temp, ph, battery);
  }
}
