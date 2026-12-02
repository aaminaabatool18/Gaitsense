# GaitSense Firmware

IoT-Based Wearable System for Real-Time Gait Anomaly Detection and Sensory Cueing.

## Hardware Components

- ESP32 DevKit V1
- MPU6050 accelerometer and gyroscope
- LED for temporary sensory cueing
- Vibration motor and compatible motor driver (pending integration)

## Implemented Features

- Real-time motion sensing using MPU6050.
- Target sampling frequency of 50 Hz.
- Window-based movement analysis.
- Rule-based identification of active-to-low-movement transitions.
- Automatic LED cue activation.
- Secure Firebase authentication and HTTPS communication.
- Sensor measurements and device heartbeat uploaded to Firestore.
- Movement event logging.
- Wi-Fi reconnection and temporary offline event buffering.
- Integration with the Flutter patient dashboard.

## Firmware Structure

- `gaitsense.ino` — Original standalone movement-monitoring firmware.
- `gaitsense_integrated/gaitsense_integrated.ino` — Firebase-integrated firmware.
- `gaitsense_integrated/firebase_cert.h` — TLS root certificates.
- `gaitsense_integrated/secrets.example.h` — Configuration template.
- `simulation/` — Initial motion simulation files.

## Configuration

1. Install Arduino IDE and ESP32 board support.
2. Install the ArduinoJson library.
3. Open the integrated firmware sketch.
4. Copy `secrets.example.h` to `secrets.h`.
5. Configure authorized Wi-Fi and Firebase device credentials.
6. Select the appropriate ESP32 board and COM port.
7. Compile and upload the firmware.

Private credentials must never be committed to GitHub.

## Current Prototype Status

The prototype successfully demonstrates motion sensing, low-movement recognition, temporary LED cueing, cloud communication and patient dashboard integration.

## Current Limitations

- Clinical Freezing of Gait detection is not yet implemented or validated.
- LED is temporarily used instead of a vibration motor.
- Offline event buffering is volatile.
- Automatic monitoring sessions are pending.
- Historical prediction and clinical analytics are pending.
- Access-control and extended reliability testing remain pending.