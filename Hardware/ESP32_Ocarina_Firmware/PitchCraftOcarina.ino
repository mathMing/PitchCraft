/*
 * PitchCraft Ocarina — ESP32-S3 Dual-Protocol BLE MIDI + Telemetry Firmware
 * Compatible with PitchCraft iOS (BLEPacketCodec v1) AND GarageBand / CoreMIDI.
 *
 * Wiring:
 *   - 4x Capacitive Touch Finger Pads: T4 (GPIO4), T5 (GPIO5), T6 (GPIO6), T7 (GPIO7)
 *   - 1x Analog Breath Pressure Sensor (e.g. XGZP6847 / BMP280 differential or electret envelope): GPIO1 (ADC1_CH0)
 *   - 1x Optional Lip Pitch-Bend Potentiometer / FSR: GPIO2 (ADC1_CH1)
 *   - 1x Battery Voltage Divider (100k/100k): GPIO3 (ADC1_CH2)
 *   - Status NeoPixel / LED: GPIO48 (built-in on ESP32-S3 DevKitC)
 */

#include <Arduino.h>
#include <NimBLEDevice.h>

// Standard Apple BLE MIDI Service & Characteristic
static const char* BLE_MIDI_SERVICE_UUID = "03B80E5A-EDE8-4B33-A751-6CE34EC4C700";
static const char* BLE_MIDI_CHAR_UUID    = "7772E5DB-3868-4112-A1A9-F2669D106BF3";

// PitchCraft Custom 8-Byte Acoustic Telemetry Service
static const char* OCARINA_SERVICE_UUID   = "50495443-4843-5241-4654-000000000001";
static const char* OCARINA_TELEMETRY_UUID = "50495443-4843-5241-4654-000000000002";

// Hardware GPIO mapping
static const int TOUCH_PINS[4] = {4, 5, 6, 7};
static const int BREATH_ADC_PIN = 1;
static const int BEND_ADC_PIN   = 2;
static const int BATT_ADC_PIN   = 3;

// Touch detection thresholds (calibrate once in ambient dry air on boot)
static uint32_t touchBaseline[4] = {0, 0, 0, 0};
static int breathBaseline = 0;

// 4-hole English Ocarina cross-fingering LUT matching BLEPacketCodec.fourHoleFingeringMIDI
static const uint8_t FINGERING_MIDI_LUT[16] = {
    76, // 0000 -> E5
    74, // 0001 -> D5
    73, // 0010 -> C#5
    72, // 0011 -> C5
    71, // 0100 -> B4
    70, // 0101 -> A#4
    69, // 0110 -> A4
    68, // 0111 -> G#4
    67, // 1000 -> G4
    66, // 1001 -> F#4
    65, // 1010 -> F4
    64, // 1011 -> E4
    63, // 1100 -> D#4
    62, // 1101 -> D4
    61, // 1110 -> C#4
    60  // 1111 -> C4
};

static NimBLEServer* pServer = nullptr;
static NimBLECharacteristic* pMidiChar = nullptr;
static NimBLECharacteristic* pTelemetryChar = nullptr;
static bool deviceConnected = false;

static uint8_t lastActiveMidi = 0;
static bool noteActive = false;

class OcarinaServerCallbacks : public NimBLEServerCallbacks {
    void onConnect(NimBLEServer* s) override {
        deviceConnected = true;
    }
    void onDisconnect(NimBLEServer* s) override {
        deviceConnected = false;
        noteActive = false;
        NimBLEDevice::startAdvertising();
    }
};

static void sendBLEMidiNote(uint8_t status, uint8_t note, uint8_t velocity) {
    if (!deviceConnected || !pMidiChar) return;
    uint16_t ts = (uint16_t)(millis() & 0x1FFF);
    uint8_t header = 0x80 | ((ts >> 7) & 0x3F);
    uint8_t timestampLow = 0x80 | (ts & 0x7F);
    uint8_t packet[5] = {header, timestampLow, status, note & 0x7F, velocity & 0x7F};
    pMidiChar->setValue(packet, sizeof(packet));
    pMidiChar->notify();
}

static void sendPitchCraftTelemetry(uint8_t breath, uint8_t keysMask, int16_t pitchBendRaw, uint8_t batteryPct) {
    if (!deviceConnected || !pTelemetryChar) return;
    uint16_t biasedBend = (uint16_t)(pitchBendRaw + 8192);
    uint8_t packet[8];
    packet[0] = 0xA5;                         // Magic header
    packet[1] = 0x01;                         // Protocol version 1
    packet[2] = breath > 127 ? 127 : breath;  // Breath pressure 0..127
    packet[3] = keysMask & 0x0F;              // 4-bit finger mask
    packet[4] = (uint8_t)(biasedBend & 0xFF); // Bend LSB
    packet[5] = (uint8_t)((biasedBend >> 8) & 0xFF); // Bend MSB
    packet[6] = batteryPct > 100 ? 100 : batteryPct;
    uint8_t checksum = 0;
    for (int i = 0; i < 7; i++) checksum ^= packet[i];
    packet[7] = checksum;

    pTelemetryChar->setValue(packet, sizeof(packet));
    pTelemetryChar->notify();
}

void setup() {
    Serial.begin(115200);
    analogReadResolution(12);

    // Calibrate resting capacitive & breath baseline over 16 samples
    for (int i = 0; i < 16; i++) {
        for (int h = 0; h < 4; h++) {
            touchBaseline[h] += touchRead(TOUCH_PINS[h]);
        }
        breathBaseline += analogRead(BREATH_ADC_PIN);
        delay(10);
    }
    for (int h = 0; h < 4; h++) touchBaseline[h] /= 16;
    breathBaseline /= 16;

    NimBLEDevice::init("PitchCraft Ocarina");
    NimBLEDevice::setPower(ESP_PWR_LVL_P6);

    pServer = NimBLEDevice::createServer();
    pServer->setCallbacks(new OcarinaServerCallbacks());

    // 1. Standard Apple BLE MIDI Service
    NimBLEService* midiService = pServer->createService(BLE_MIDI_SERVICE_UUID);
    pMidiChar = midiService->createCharacteristic(
        BLE_MIDI_CHAR_UUID,
        NIMBLE_PROPERTY::READ | NIMBLE_PROPERTY::NOTIFY | NIMBLE_PROPERTY::WRITE_NR
    );
    midiService->start();

    // 2. PitchCraft Low-Latency Telemetry Service
    NimBLEService* ocarinaService = pServer->createService(OCARINA_SERVICE_UUID);
    pTelemetryChar = ocarinaService->createCharacteristic(
        OCARINA_TELEMETRY_UUID,
        NIMBLE_PROPERTY::READ | NIMBLE_PROPERTY::NOTIFY
    );
    ocarinaService->start();

    NimBLEAdvertising* advertising = NimBLEDevice::getAdvertising();
    advertising->addServiceUUID(BLE_MIDI_SERVICE_UUID);
    advertising->addServiceUUID(OCARINA_SERVICE_UUID);
    advertising->setScanResponse(true);
    advertising->start();

    Serial.println("PitchCraft Ocarina BLE ready.");
}

void loop() {
    uint8_t keysMask = 0;
    for (int h = 0; h < 4; h++) {
        uint32_t reading = touchRead(TOUCH_PINS[h]);
        // On ESP32-S3, finger touch raises raw touch counter significantly above baseline
        if (reading > touchBaseline[h] + (touchBaseline[h] / 4)) {
            keysMask |= (1 << h);
        }
    }

    int breathDelta = max(0, analogRead(BREATH_ADC_PIN) - breathBaseline);
    uint8_t breathMidi = (uint8_t)constrain(map(breathDelta, 40, 1800, 0, 127), 0, 127);

    int bendAdc = analogRead(BEND_ADC_PIN);
    int16_t pitchBendRaw = (int16_t)constrain(map(bendAdc, 0, 4095, -4096, 4096), -8192, 8191);
    if (abs(pitchBendRaw) < 180) pitchBendRaw = 0; // Center deadband

    uint8_t batteryPct = 95; // Optional voltage divider scaling on BATT_ADC_PIN
    uint8_t targetMidi = FINGERING_MIDI_LUT[keysMask & 0x0F];

    // Send 50 Hz telemetry stream to PitchCraft iOS
    sendPitchCraftTelemetry(breathMidi, keysMask, pitchBendRaw, batteryPct);

    // Emit standard BLE MIDI NoteOn / NoteOff transitions with breath hysteresis
    if (breathMidi >= 14) {
        if (!noteActive || targetMidi != lastActiveMidi) {
            if (noteActive) {
                sendBLEMidiNote(0x80, lastActiveMidi, 0);
            }
            sendBLEMidiNote(0x90, targetMidi, breathMidi);
            lastActiveMidi = targetMidi;
            noteActive = true;
        }
    } else if (breathMidi <= 8 && noteActive) {
        sendBLEMidiNote(0x80, lastActiveMidi, 0);
        noteActive = false;
    }

    delay(20); // 50 Hz frame cadence
}
