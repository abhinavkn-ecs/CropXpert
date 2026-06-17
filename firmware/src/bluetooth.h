#ifndef BLUETOOTH_H
#define BLUETOOTH_H

#include <SoftwareSerial.h>

// RX pin 10, TX pin 11 on Arduino
SoftwareSerial BTSerial(10, 11);

void setupBluetooth() {
  // HC-05 default baud rate is usually 9600 for communication mode
  BTSerial.begin(9600);
  
  // Also begin hardware serial for debugging
  Serial.begin(9600);
  Serial.println("CropXpert Sensor Node Initialized.");
}

void sendSensorData(float moisture, float temperature, float ph, float battery) {
  // Format the data as JSON expected by the CropXpert Flutter App
  // Format: {"moisture": 45.0, "temperature": 26.5, "ph": 6.8, "battery": 85.0}
  
  String payload = "{";
  payload += "\"moisture\":" + String(moisture, 1) + ",";
  payload += "\"temperature\":" + String(temperature, 1) + ",";
  payload += "\"ph\":" + String(ph, 1) + ",";
  payload += "\"battery\":" + String(battery, 0);
  payload += "}";
  
  // Send over Bluetooth
  BTSerial.println(payload);
  
  // Echo to Serial monitor for debugging
  Serial.println("Sent: " + payload);
}

#endif
