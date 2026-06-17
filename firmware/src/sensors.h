#ifndef SENSORS_H
#define SENSORS_H

#include <DHT.h>

// Pin Definitions
#define DHTPIN 2       // DHT11 data pin connected to digital pin 2
#define DHTTYPE DHT11  // Using DHT11

#define MOISTURE_PIN A0 // Analog pin for Soil Moisture Sensor
#define PH_PIN A1       // Analog pin for pH Sensor (if available, otherwise mocked)
#define BATTERY_PIN A2  // Analog pin for battery voltage divider

// Moisture Calibration Values (Need to be tuned for the specific sensor)
const int AirValue = 600;   // Analog value in dry air
const int WaterValue = 300; // Analog value in water

DHT dht(DHTPIN, DHTTYPE);

void setupSensors() {
  dht.begin();
  // Analog pins don't strictly need pinMode(INPUT), but good practice
  pinMode(MOISTURE_PIN, INPUT);
  pinMode(PH_PIN, INPUT);
  pinMode(BATTERY_PIN, INPUT);
}

float readTemperature() {
  float t = dht.readTemperature();
  if (isnan(t)) {
    return -999.0; // Error value
  }
  return t;
}

float readHumidity() {
  float h = dht.readHumidity();
  if (isnan(h)) {
    return -999.0;
  }
  return h;
}

float readMoisturePercentage() {
  int sensorValue = analogRead(MOISTURE_PIN);
  
  // Map the analog value to a percentage (0-100)
  // Ensure we don't go out of bounds
  int percentage = map(sensorValue, AirValue, WaterValue, 0, 100);
  if (percentage < 0) {
    percentage = 0;
  } else if (percentage > 100) {
    percentage = 100;
  }
  
  return (float)percentage;
}

float readPH() {
  // Read analog value from pH sensor
  // Placeholder formula: normally you map analog voltage to pH based on calibration buffers
  int sensorValue = analogRead(PH_PIN);
  float voltage = sensorValue * (5.0 / 1023.0);
  
  // Simplified hypothetical linear mapping: 0V -> pH 0, 5V -> pH 14
  // In reality, it's typically: pH = 7 - (voltage - 2.5) * calibrationFactor
  float ph = 7.0 + (2.5 - voltage) * 3.5; 
  
  // Constrain between 0 and 14
  if (ph < 0.0) ph = 0.0;
  if (ph > 14.0) ph = 14.0;
  
  return ph;
}

float readBatteryPercentage() {
  // Assuming a voltage divider measuring a 3.7V LiPo battery
  // Max voltage ~4.2V, Min voltage ~3.3V
  int sensorValue = analogRead(BATTERY_PIN);
  float voltage = sensorValue * (5.0 / 1023.0); 
  
  // Assuming 1:1 divider for safety, so voltage measured is half.
  // Real battery voltage = voltage * 2
  float batteryVoltage = voltage * 2.0;
  
  // Map 3.3V - 4.2V to 0% - 100%
  float percentage = (batteryVoltage - 3.3) / (4.2 - 3.3) * 100.0;
  
  if (percentage < 0.0) percentage = 0.0;
  if (percentage > 100.0) percentage = 100.0;
  
  return percentage;
}

#endif
