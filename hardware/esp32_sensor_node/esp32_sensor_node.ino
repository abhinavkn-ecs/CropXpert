/*
 * =========================================================================================
 * CropXpert All-in-One Sensor Node (ESP32 - BLE Enabled)
 * =========================================================================================
 * This code supports:
 * 1.  DS18B20 (Waterproof Temperature)
 * 2.  Capacitive Soil Moisture Sensor
 * 3.  NRF24L01 (Long Range Wireless)
 * 4.  MAX485 (RS485 Serial)
 * 5.  Bluetooth Low Energy (BLE)
 * =========================================================================================
 */

#include <OneWire.h>
#include <DallasTemperature.h>
#include <SPI.h>
#include <nRF24L01.h>
#include <RF24.h>

// Bluetooth Classic Library for ESP32
#include "BluetoothSerial.h"
#if !defined(CONFIG_BT_ENABLED) || !defined(CONFIG_BLUEDROID_ENABLED)
#error Bluetooth is not enabled! Please run `make menuconfig` to and enable it
#endif
BluetoothSerial SerialBT;

// -----------------------------------------------------------------------------------------
// PINS DEFINITION
// -----------------------------------------------------------------------------------------
// 1. DS18B20
const int ONE_WIRE_BUS = 21;

// 2. Capacitive Soil Moisture
const int SOIL_PIN = 34;

// 3. NRF24L01
const int NRF_CE_PIN = 5;
const int NRF_CSN_PIN = 15;

// 4. RS485 (MAX485)
const int RS485_TX_PIN = 17;
const int RS485_RX_PIN = 16;
const int RS485_DE_RE_PIN = 2;

// -----------------------------------------------------------------------------------------
// OBJECTS & GLOBALS
// -----------------------------------------------------------------------------------------
OneWire oneWire(ONE_WIRE_BUS);
DallasTemperature sensors(&oneWire);
RF24 radio(NRF_CE_PIN, NRF_CSN_PIN);

const byte address[6] = "00001";
const int AirValue = 3200;
const int WaterValue = 1300;



void setup() {
  Serial.begin(115200);
  Serial.println("\n--- CropXpert ESP32 BLE Node Starting ---");

  // RS485
  Serial2.begin(9600, SERIAL_8N1, RS485_RX_PIN, RS485_TX_PIN);
  pinMode(RS485_DE_RE_PIN, OUTPUT);
  digitalWrite(RS485_DE_RE_PIN, LOW);

  // DS18B20
  sensors.begin();

  // NRF24L01
  if (radio.begin()) {
    radio.openWritingPipe(address);
    radio.setPALevel(RF24_PA_MAX);
    radio.stopListening();
  }

  pinMode(SOIL_PIN, INPUT);

  // ---------------------------------------------------------------------------------------
  // INITIALIZE BLUETOOTH CLASSIC
  // ---------------------------------------------------------------------------------------
  SerialBT.begin("CropXpert Sensor");
  Serial.println("Bluetooth Classic Setup Complete. Devices can now pair to 'CropXpert Sensor'");
}

void loop() {
  // --- 1. SENSOR READINGS ---
  int soilRaw = analogRead(SOIL_PIN);
  float moisture = map(soilRaw, AirValue, WaterValue, 0, 100);
  moisture = constrain(moisture, 0, 100);

  sensors.requestTemperatures();
  float tempC = sensors.getTempCByIndex(0);
  if (tempC < -50) tempC = 0.0;

  // --- 2. DATA PACKAGING ---
  // Must match exactly what the Flutter app expects
  String dataPacket = "S:" + String(moisture, 1) + "," + String(tempC, 1) + ",E\n";

  // --- 3. TRANSMISSION ---
  // A. Bluetooth Classic Transmit
  SerialBT.print(dataPacket);

  // B. NRF24L01
  char text[32];
  dataPacket.toCharArray(text, 32);
  radio.write(&text, sizeof(text));

  // C. Hardware Serial
  Serial.print("DATA: ");
  Serial.print(dataPacket); // Packet already contains \n

  // D. RS485
  digitalWrite(RS485_DE_RE_PIN, HIGH);
  Serial2.print(dataPacket);
  delay(10);
  digitalWrite(RS485_DE_RE_PIN, LOW);



  delay(2000); 
}
