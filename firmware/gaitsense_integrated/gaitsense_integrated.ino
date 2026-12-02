#include <Wire.h>
#include <math.h>
#include <WiFi.h>
#include <WiFiClientSecure.h>
#include <HTTPClient.h>
#include <ArduinoJson.h>
#include <time.h>
#include <freertos/FreeRTOS.h>
#include <freertos/task.h>
#include <freertos/queue.h>

#include "firebase_cert.h"
#include "secrets.h"

// ========================================
// HARDWARE CONFIGURATION
// ========================================

const byte sensorAddress = 0x68;
const int ledPin = 23;

const unsigned long sampleInterval = 20000;
const int windowSize = 50;

unsigned long lastSampleTime = 0;
bool sensorReady = false;

// ========================================
// MOVEMENT STATISTICS
// ========================================

int sampleCount = 0;

float gyroSum = 0;
float gyroSquareSum = 0;
float accelSum = 0;
float accelSquareSum = 0;

float gyroStd = 0;
float accelStd = 0;

bool lowMotion = false;

const float LOW_GYRO_STD = 3.0f;
const float LOW_ACCEL_STD = 0.025f;

const float ACTIVE_GYRO_STD = 6.0f;
const float ACTIVE_ACCEL_STD = 0.060f;

bool wasMoving = false;
int lowMotionWindows = 0;

// ========================================
// LED CUE
// ========================================

bool cueActive = false;
unsigned long cueStart = 0;

int motionChangeFlag = 0;
int cueFlag = 0;

// ========================================
// FIREBASE CONFIGURATION
// ========================================

String idToken = "";

unsigned long lastAuthentication = 0;

const unsigned long AUTH_INTERVAL = 3000000;
const unsigned long UPLOAD_INTERVAL = 5000;

const char* DEVICE_ID = "esp32_001";

// Set true for Serial Plotter.
// Set false for Firebase diagnostic messages.
const bool PLOTTER_MODE = false;

// ========================================
// THREAD-SAFE DATA QUEUES
// ========================================

struct MonitoringData {
  float accelMagnitude;
  float gyroMagnitude;
  float gyroStd;
  float accelStd;
  bool lowMotion;
  bool cueActive;
  unsigned long capturedAt;
};

struct MovementEvent {
  char eventId[64];
};

QueueHandle_t monitoringQueue = nullptr;
QueueHandle_t eventQueue = nullptr;

uint32_t eventSequence = 0;
uint32_t bootNonce = 0;

// ========================================
// SERIAL LOGGING
// ========================================

void logMessage(const String& message) {
  if (!PLOTTER_MODE) {
    Serial.println(message);
  }
}

// ========================================
// MPU6050 FUNCTIONS
// ========================================

int16_t read16() {
  uint8_t highByte = Wire.read();
  uint8_t lowByte = Wire.read();

  return (int16_t)(
    (uint16_t(highByte) << 8) | lowByte
  );
}

bool writeRegister(byte reg, byte value) {
  Wire.beginTransmission(sensorAddress);
  Wire.write(reg);
  Wire.write(value);

  return Wire.endTransmission() == 0;
}

void resetWindow() {
  sampleCount = 0;

  gyroSum = 0;
  gyroSquareSum = 0;

  accelSum = 0;
  accelSquareSum = 0;
}

// ========================================
// MOVEMENT EVENT QUEUE
// ========================================

void queueMovementEvent() {
  if (eventQueue == nullptr) return;

  MovementEvent event;

  snprintf(
    event.eventId,
    sizeof(event.eventId),
    "%08lx_%lu_%lu",
    (unsigned long)bootNonce,
    millis(),
    (unsigned long)eventSequence++
  );

  if (xQueueSend(eventQueue, &event, 0) != pdTRUE) {
    logMessage("Warning: movement event queue full");
  }
}

// ========================================
// LED CUE FUNCTIONS
// ========================================

void startCue() {
  cueActive = true;
  cueStart = millis();

  queueMovementEvent();

  logMessage("Low-movement cue triggered");
}

void updateCue() {
  if (!cueActive) {
    digitalWrite(ledPin, LOW);
    cueFlag = 0;
    return;
  }

  unsigned long elapsed = millis() - cueStart;

  if (elapsed < 200 ||
      (elapsed >= 400 && elapsed < 600)) {

    digitalWrite(ledPin, HIGH);
    cueFlag = 1;

  } else {

    digitalWrite(ledPin, LOW);
    cueFlag = 0;
  }

  if (elapsed >= 800) {
    cueActive = false;

    digitalWrite(ledPin, LOW);
    cueFlag = 0;
  }
}

// ========================================
// WIFI CONNECTION
// ========================================

bool connectWiFi() {
  if (WiFi.status() == WL_CONNECTED) {
    return true;
  }

  WiFi.mode(WIFI_STA);
  WiFi.begin(WIFI_SSID, WIFI_PASSWORD);

  logMessage("Connecting to Wi-Fi...");

  unsigned long start = millis();

  while (WiFi.status() != WL_CONNECTED) {
    vTaskDelay(pdMS_TO_TICKS(500));

    if (millis() - start > 20000) {
      logMessage("Wi-Fi connection failed");
      return false;
    }
  }

  logMessage("Wi-Fi connected!");
  return true;
}

// ========================================
// CLOCK SYNCHRONIZATION
// ========================================

bool synchronizeClock() {
  if (time(nullptr) >= 1700000000) {
    return true;
  }

  configTime(
    0, 0,
    "time.google.com",
    "pool.ntp.org"
  );

  unsigned long start = millis();

  while (time(nullptr) < 1700000000) {
    vTaskDelay(pdMS_TO_TICKS(500));

    if (millis() - start > 20000) {
      logMessage("Clock synchronization failed");
      return false;
    }
  }

  logMessage("Clock synchronized!");
  return true;
}

// ========================================
// FIREBASE AUTHENTICATION
// ========================================

bool authenticateFirebase() {
  WiFiClientSecure client;
  client.setCACert(FIREBASE_ROOT_CA);

  HTTPClient https;
  https.setTimeout(15000);

  String url =
    "https://identitytoolkit.googleapis.com/v1/"
    "accounts:signInWithPassword?key=";

  url += FIREBASE_API_KEY;

  if (!https.begin(client, url)) {
    return false;
  }

  https.addHeader(
    "Content-Type",
    "application/json"
  );

  JsonDocument request;

  request["email"] = DEVICE_EMAIL;
  request["password"] = DEVICE_PASSWORD;
  request["returnSecureToken"] = true;

  String payload;
  serializeJson(request, payload);

  logMessage("Authenticating with Firebase...");

  int httpCode = https.POST(payload);

  if (httpCode != 200) {
    logMessage(
      "Authentication failed: " + String(httpCode)
    );

    https.end();
    return false;
  }

  JsonDocument response;

  DeserializationError error =
    deserializeJson(response, https.getString());

  if (error) {
    https.end();
    return false;
  }

  idToken = response["idToken"].as<String>();

  https.end();

  if (idToken.length() == 0) {
    return false;
  }

  lastAuthentication = millis();

  logMessage("Firebase authentication successful!");

  return true;
}

// ========================================
// FIRESTORE DOCUMENT PATH
// ========================================

String getDevicePath() {
  String path = "projects/";

  path += FIREBASE_PROJECT_ID;
  path += "/databases/(default)/documents/devices/";
  path += DEVICE_ID;

  return path;
}

// ========================================
// FIRESTORE COMMIT REQUEST
// ========================================

int commitToFirestore(JsonDocument& request) {
  WiFiClientSecure client;
  client.setCACert(FIREBASE_ROOT_CA);

  HTTPClient https;
  https.setTimeout(15000);

  String url =
    "https://firestore.googleapis.com/v1/projects/";

  url += FIREBASE_PROJECT_ID;
  url += "/databases/(default)/documents:commit";

  if (!https.begin(client, url)) {
    return -1;
  }

  https.addHeader(
    "Content-Type",
    "application/json"
  );

  https.addHeader(
    "Authorization",
    "Bearer " + idToken
  );

  String payload;
  serializeJson(request, payload);

  int httpCode = https.POST(payload);

  if (httpCode != 200) {
    logMessage(
      "Firestore error: " + String(httpCode)
    );

    if (httpCode > 0) {
      logMessage(https.getString());
    }
  }

  https.end();

  if (httpCode == 401) {
    idToken = "";
  }

  return httpCode;
}

// ========================================
// UPLOAD ACTUAL MONITORING DATA
// ========================================

bool uploadMonitoringData(
  const MonitoringData& data
) {
  JsonDocument request;

  JsonObject write =
    request["writes"].add<JsonObject>();

  write["update"]["name"] = getDevicePath();

  JsonObject fields =
    write["update"]["fields"].to<JsonObject>();

  fields["deviceStatus"]["stringValue"] =
    "online";

  fields["accelMagnitude"]["doubleValue"] =
    data.accelMagnitude;

  fields["gyroMagnitude"]["doubleValue"] =
    data.gyroMagnitude;

  fields["gyroStd"]["doubleValue"] =
    data.gyroStd;

  fields["accelStd"]["doubleValue"] =
    data.accelStd;

  fields["lowMotion"]["booleanValue"] =
    data.lowMotion;

  fields["cueActive"]["booleanValue"] =
    data.cueActive;

  JsonObject transform =
    write["updateTransforms"].add<JsonObject>();

  transform["fieldPath"] = "lastSeen";

  transform["setToServerValue"] =
    "REQUEST_TIME";

  if (commitToFirestore(request) == 200) {
    logMessage("Monitoring data uploaded!");

    if (!PLOTTER_MODE) {
      Serial.print("Accel: ");
      Serial.print(data.accelMagnitude, 3);

      Serial.print(" | Gyro: ");
      Serial.print(data.gyroMagnitude, 3);

      Serial.print(" | Low motion: ");
      Serial.println(
        data.lowMotion ? "true" : "false"
      );
    }

    return true;
  }

  return false;
}

// ========================================
// UPLOAD MOVEMENT EVENT
// ========================================

bool uploadMovementEvent(
  const MovementEvent& event
) {
  JsonDocument request;

  JsonObject write =
    request["writes"].add<JsonObject>();

  String eventPath = getDevicePath();

  eventPath += "/events/";
  eventPath += event.eventId;

  write["update"]["name"] = eventPath;

  write["currentDocument"]["exists"] = false;

  write["update"]["fields"]
       ["eventType"]["stringValue"] =
       "low_movement_cue";

  JsonObject transform =
    write["updateTransforms"].add<JsonObject>();

  transform["fieldPath"] = "timestamp";

  transform["setToServerValue"] =
    "REQUEST_TIME";

  int code = commitToFirestore(request);

  if (code == 200) {
    logMessage("Movement event uploaded!");
    return true;
  }

  return false;
}

// ========================================
// BACKGROUND NETWORKING TASK
// ========================================

void firebaseTask(void* parameter) {
  unsigned long lastUpload = 0;
  unsigned long lastEventAttempt = 0;

  MonitoringData data;
  MovementEvent event;

  while (true) {

    if (!connectWiFi()) {
      vTaskDelay(pdMS_TO_TICKS(5000));
      continue;
    }

    if (!synchronizeClock()) {
      vTaskDelay(pdMS_TO_TICKS(5000));
      continue;
    }

    // Reauthenticate before token expiration
    if (idToken.length() == 0 ||
        millis() - lastAuthentication >= AUTH_INTERVAL) {

      if (!authenticateFirebase()) {
        vTaskDelay(pdMS_TO_TICKS(5000));
        continue;
      }
    }

    // Upload latest valid monitoring snapshot
    if (millis() - lastUpload >= UPLOAD_INTERVAL) {

      lastUpload = millis();

      if (xQueuePeek(
          monitoringQueue,
          &data,
          0
        ) == pdTRUE) {

        if (millis() - data.capturedAt < 3000) {
          uploadMonitoringData(data);
        }
      }
    }

    // Retry pending movement events
    if (idToken.length() > 0 &&
        millis() - lastEventAttempt >= 5000) {

      lastEventAttempt = millis();

      if (xQueuePeek(
          eventQueue,
          &event,
          0
        ) == pdTRUE) {

        if (uploadMovementEvent(event)) {
          xQueueReceive(
            eventQueue,
            &event,
            0
          );
        }
      }
    }

    vTaskDelay(pdMS_TO_TICKS(100));
  }
}

// ========================================
// SETUP
// ========================================

void setup() {
  Serial.begin(115200);

  pinMode(ledPin, OUTPUT);
  digitalWrite(ledPin, LOW);

  logMessage(
    "\nGaitSense Integrated Firmware"
  );

  bootNonce = esp_random();

  monitoringQueue = xQueueCreate(
    1,
    sizeof(MonitoringData)
  );

  eventQueue = xQueueCreate(
    30,
    sizeof(MovementEvent)
  );

  Wire.begin(21, 22);
  Wire.setClock(400000);

  delay(100);

  bool ok = true;

  ok &= writeRegister(0x6B, 0x00);
  ok &= writeRegister(0x1C, 0x00);
  ok &= writeRegister(0x1B, 0x00);

  if (!ok) {
    logMessage("MPU6050 initialization failed!");
    return;
  }

  sensorReady = true;

  logMessage("MPU6050 initialized!");

  if (monitoringQueue != nullptr &&
      eventQueue != nullptr) {

    BaseType_t result = xTaskCreatePinnedToCore(
      firebaseTask,
      "FirebaseTask",
      16384,
      nullptr,
      1,
      nullptr,
      0
    );

    if (result != pdPASS) {
      logMessage("Firebase task creation failed!");
    }

  } else {

    logMessage("Queue initialization failed!");
  }

  lastSampleTime = micros();

  logMessage("Movement monitoring started!");
}

// ========================================
// MAIN SENSOR LOOP
// ========================================

void loop() {

  updateCue();

  if (!sensorReady) {
    delay(10);
    return;
  }

  unsigned long now = micros();

  if ((unsigned long)(now - lastSampleTime)
      < sampleInterval) {

    delay(1);
    return;
  }

  // Avoid bursts of catch-up samples
  lastSampleTime = now;

  Wire.beginTransmission(sensorAddress);
  Wire.write(0x3B);

  if (Wire.endTransmission(false) != 0) {
    return;
  }

  if (Wire.requestFrom(
      sensorAddress,
      (uint8_t)14
    ) != 14) {

    return;
  }

  // Accelerometer
  int16_t axRaw = read16();
  int16_t ayRaw = read16();
  int16_t azRaw = read16();

  read16(); // Skip temperature

  // Gyroscope
  int16_t gxRaw = read16();
  int16_t gyRaw = read16();
  int16_t gzRaw = read16();

  // Convert to physical units
  float ax = axRaw / 16384.0f;
  float ay = ayRaw / 16384.0f;
  float az = azRaw / 16384.0f;

  float gx = gxRaw / 131.0f;
  float gy = gyRaw / 131.0f;
  float gz = gzRaw / 131.0f;

  float accelMagnitude = sqrt(
    ax * ax + ay * ay + az * az
  );

  float gyroMagnitude = sqrt(
    gx * gx + gy * gy + gz * gz
  );

  // Collect motion statistics
  gyroSum += gyroMagnitude;

  gyroSquareSum +=
    gyroMagnitude * gyroMagnitude;

  accelSum += accelMagnitude;

  accelSquareSum +=
    accelMagnitude * accelMagnitude;

  sampleCount++;

  // Analyze every 50 samples
  if (sampleCount >= windowSize) {

    float avgGyro = gyroSum / sampleCount;
    float avgAccel = accelSum / sampleCount;

    float gyroVariance =
      gyroSquareSum / sampleCount -
      avgGyro * avgGyro;

    float accelVariance =
      accelSquareSum / sampleCount -
      avgAccel * avgAccel;

    gyroVariance = max(0.0f, gyroVariance);
    accelVariance = max(0.0f, accelVariance);

    gyroStd = sqrt(gyroVariance);
    accelStd = sqrt(accelVariance);

    lowMotion =
      gyroStd < LOW_GYRO_STD &&
      accelStd < LOW_ACCEL_STD;

    bool activeMotion =
      gyroStd > ACTIVE_GYRO_STD ||
      accelStd > ACTIVE_ACCEL_STD;

    motionChangeFlag = 0;

    if (activeMotion) {

      wasMoving = true;
      lowMotionWindows = 0;

    } else if (lowMotion) {

      if (lowMotionWindows < 2) {
        lowMotionWindows++;
      }

      if (wasMoving && lowMotionWindows >= 2) {

        motionChangeFlag = 1;

        startCue();

        wasMoving = false;
      }

    } else {

      lowMotionWindows = 0;
    }

    resetWindow();
  }

  updateCue();

  // Share actual readings with networking task
  MonitoringData data;

  data.accelMagnitude = accelMagnitude;
  data.gyroMagnitude = gyroMagnitude;
  data.gyroStd = gyroStd;
  data.accelStd = accelStd;
  data.lowMotion = lowMotion;
  data.cueActive = cueActive;
  data.capturedAt = millis();

  if (monitoringQueue != nullptr) {
    xQueueOverwrite(monitoringQueue, &data);
  }

  // Original Serial Plotter output
  if (PLOTTER_MODE) {

    Serial.print("AccelMag:");
    Serial.print(accelMagnitude, 3);

    Serial.print("\tGyroScaled:");
    Serial.print(gyroMagnitude / 20.0f, 3);

    Serial.print("\tMotionChange:");
    Serial.print(motionChangeFlag);

    Serial.print("\tLED:");
    Serial.println(cueFlag);
  }
}