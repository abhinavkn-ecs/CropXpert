#include <DHT.h>
#include "BluetoothSerial.h"

// New most suitable pin mapping
#define SOIL_PIN 34
#define DHT_PIN 23    // Moved to safe, neutral GPIO 23
#define DHTTYPE DHT11

// Initialize DHT sensor
DHT dht(DHT_PIN, DHTTYPE);

// Initialize Bluetooth Serial for ESP32
BluetoothSerial SerialBT;

void setup() {
  // Start the serial hardware at 115200 baud
  Serial.begin(115200);
  delay(1000); 
  Serial.println("--- CropXpert Optimised Safe-Pin Boot ---");
  
  // Initialize the DHT11 sensor
  dht.begin();
  
  // Configure the analog pin for input
  pinMode(SOIL_PIN, INPUT);

  // Start the Bluetooth Server. This is the name you will click in the Flutter App!
  SerialBT.begin("CropXpert Sensor");
  Serial.println("Bluetooth started! Waiting for mobile app to connect...");
}

void loop() {
  // 1. Read Soil Moisture (Analog Raw Value)
  // ESP32 ADC resolution is 12-bit (returns values from 0 to 4095)
  int soilRaw = analogRead(SOIL_PIN);
  
  // Convert Raw Value to a Percentage (0% to 100%)
  // You may need to calibrate these values based on your specific sensor: 
  // 4095 usually means completely dry (in air), 1000 usually means completely wet (in water)
  int moisturePercent = map(soilRaw, 4095, 1000, 0, 100);
  moisturePercent = constrain(moisturePercent, 0, 100); // Prevent negative or >100 values
  
  // 2. Read Temperature and Humidity from DHT11
  float humidity = dht.readHumidity();
  delay(50); 
  float temperature = dht.readTemperature();

  // Diagnostics check
  if (isnan(temperature) || isnan(humidity)) {
    Serial.print("[Sensor Error] Check DHT11 Wiring on G23! | Soil Raw: ");
    Serial.println(soilRaw);
    delay(2000);
    return;
  }

  // 3. Format the data into JSON specifically for the CropXpert Flutter App
  // The app expects exactly: {"moisture": X, "temperature": Y}
  String jsonPayload = "{";
  jsonPayload += "\"moisture\":" + String(moisturePercent) + ",";
  jsonPayload += "\"temperature\":" + String(temperature);
  jsonPayload += "}";

  // 4. Send the JSON payload over Bluetooth to the App
  SerialBT.println(jsonPayload);

  // 5. Print the payload to the Serial Monitor for debugging
  Serial.print("Sent via BT -> Soil Moisture Raw: ");
  Serial.print(soilRaw);
  Serial.print(" | Temp: ");
  Serial.print(temperature, 1);
  Serial.print(" °C | Humidity: ");
  Serial.print(humidity, 1);
  Serial.println(" %");

  // Wait 2.5 seconds before the next reading
  delay(2500); 
}
