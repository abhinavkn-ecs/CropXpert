/*
 * =========================================================================================
 * CropXpert All-in-One Sensor Node (Arduino UNO)
 * =========================================================================================
 * This code supports:
 * 1.  DS18B20 (Waterproof Temperature Sensor)
 * 2.  Capacitive Soil Moisture Sensor (Analog)
 * 3.  Bluetooth Module (HC-05, HC-06, or HM-10) via SoftwareSerial
 * =========================================================================================
 * 
 * REQUIRED LIBRARIES (Install via Arduino Library Manager):
 * - OneWire
 * - DallasTemperature
 * 
 * SETUP & WIRING:
 * - Bluetooth RX  -> Arduino Pin 11 (Tip: Use a voltage divider to drop 5V down to 3.3V)
 * - Bluetooth TX  -> Arduino Pin 10
 * - DS18B20       -> Arduino Pin 4 (Requires a 4.7k Pull-up resistor to 5V)
 * - Moisture      -> Arduino Pin A0
 */

#include <OneWire.h>
#include <DallasTemperature.h>
#include <SoftwareSerial.h>

// --- Pin Definitions ---
const int MOISTURE_PIN = A0;   // Capacitive Moisture Sensor
const int ONE_WIRE_BUS = 4;    // DS18B20 Temperature Sensor
const int BLE_RX_PIN = 10;     // Connect to Bluetooth module TX pin
const int BLE_TX_PIN = 11;     // Connect to Bluetooth module RX pin

// --- Object Initialization ---
SoftwareSerial btSerial(BLE_RX_PIN, BLE_TX_PIN);
OneWire oneWire(ONE_WIRE_BUS);
DallasTemperature sensors(&oneWire);

// --- Moisture Calibration Values ---
// Note: Calibrate for your specific sensor. Max value for Arduino Uno ADC is 1023.
// Dry air gives a higher value, submerged in water gives a lower value.
const int AirValue = 600;   
const int WaterValue = 300; 

void setup() {
  // Initialize Hardware Serial (for USB Debugging in Serial Monitor)
  Serial.begin(9600);      
  
  // Initialize Bluetooth Software Serial. baud rate is 9600 for HC-05/HM-10
  btSerial.begin(9600); 

  // Initialize Temperature Sensor
  sensors.begin();

  Serial.println("\n--- CropXpert Arduino UNO Sensor Node Started ---");
}

void loop() {
  // --- 1. Read Soil Moisture ---
  int rawAnalog = analogRead(MOISTURE_PIN);
  
  // Map raw sensor values to 0-100 percentage based on calibration values
  int moisturePercent = map(rawAnalog, AirValue, WaterValue, 0, 100);
  moisturePercent = constrain(moisturePercent, 0, 100); // Prevent values below 0 or above 100

  // --- 2. Read Temperature ---
  sensors.requestTemperatures(); 
  float tempC = sensors.getTempCByIndex(0);
  
  // Handle disconnected temp sensor (-127 is returned on error, we safeguard < -50)
  String tempDisplay = (tempC <= -50.0) ? "Err" : String(tempC, 1);

  // --- 3. Format Data Packet ---
  // The Flutter app parses the exact format: S:Moisture,Temperature\n
  // We construct the string and ensure a newline (\n) ends the packet
  String dataPacket = "S:" + String(moisturePercent) + "," + tempDisplay + "\n";
  
  // --- 4. Transmit Data ---
  // Send data over Bluetooth to the Flutter app
  btSerial.print(dataPacket);
  
  // Print everything to the Arduino IDE Serial Monitor for local debugging
  Serial.print("Raw: "); Serial.print(rawAnalog);
  Serial.print(" | Moist: "); Serial.print(moisturePercent);
  Serial.print("% | Temp: "); Serial.print(tempDisplay); 
  Serial.println("C | Sent: " + dataPacket.substring(0, dataPacket.length() - 1)); // We slice -1 just to hide \n in print

  // Wait 2 seconds before sending the next reading
  delay(2000); 
}
