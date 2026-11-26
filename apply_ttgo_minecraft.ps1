$ErrorActionPreference = "Stop"

# Run this from the root of a freshly downloaded/cloned BlueGamepad repository.
$root = (Get-Location).Path
$required = @(
  "main\main.cpp",
  "components\Common\include\GPIOs.h",
  "components\Common\include\Buttons.h",
  "components\Common\include\Parameters.h",
  "components\Common\GPIOs.cpp",
  "components\retroblue_api\retroblue_main.cpp"
)
foreach ($file in $required) {
  if (-not (Test-Path (Join-Path $root $file))) {
    throw "This does not look like the BlueGamepad repository root. Missing: $file"
  }
}

$backup = Join-Path $root ("ttgo-minecraft-backup-" + (Get-Date -Format "yyyyMMdd-HHmmss"))
New-Item -ItemType Directory -Path $backup | Out-Null
foreach ($file in $required) {
  $source = Join-Path $root $file
  $dest = Join-Path $backup $file
  New-Item -ItemType Directory -Force -Path (Split-Path $dest) | Out-Null
  Copy-Item $source $dest
}
Write-Host "Original files backed up to $backup"

# Configure a classic TTGO T-Display ESP32 for the custom Minecraft input map.
$gpioHeader = @'
#ifndef GPIOS_H
#define GPIOS_H

#include "driver/adc.h"
#include "driver/gpio.h"
#include "Parameters.h"

// Legacy encoder pins, unused in this analog-joystick build.
#define GPIO_ENCODER_IX         GPIO_NUM_35
#define GPIO_ENCODER_QX         GPIO_NUM_34
#define GPIO_ENCODER_IY         GPIO_NUM_32
#define GPIO_ENCODER_QY         GPIO_NUM_33

// Your joystick: VRX=GPIO32, VRY=GPIO33.
#define ADC_STICK_LX        ADC1_CHANNEL_4  // GPIO32
#define ADC_STICK_LY        ADC1_CHANNEL_5  // GPIO33
#define ADC_STICK_RX        ADC1_CHANNEL_6  // unused
#define ADC_STICK_RY        ADC1_CHANNEL_7  // unused; GPIO35 is onboard mode button

#define ADC_TRIGGER_L       ADC1_CHANNEL_4
#define ADC_TRIGGER_R       ADC1_CHANNEL_5

// Minecraft inputs. The stock project pin assignments are intentionally
// replaced because several stock pins conflict with the TTGO display.
#define GPIO_BTN_L2         GPIO_NUM_15     // ZL: Place / Use
#define GPIO_BTN_R2         GPIO_NUM_12     // ZR: Mine / Attack
#define GPIO_BTN_L3         GPIO_NUM_25     // Joystick click: Sprint
#define GPIO_BTN_R3         GPIO_NUM_3      // unused

// Unused D-pad pins; not included in the configured input mask.
#define GPIO_BTN_DPAD_UP    GPIO_NUM_26
#define GPIO_BTN_DPAD_DOWN  GPIO_NUM_27
#define GPIO_BTN_DPAD_LEFT  GPIO_NUM_2
#define GPIO_BTN_DPAD_RIGHT GPIO_NUM_14

#define GPIO_BTN_SELECT     GPIO_NUM_12
#define GPIO_BTN_START      GPIO_NUM_13
#define GPIO_BTN_L1         GPIO_NUM_22     // Previous hotbar item
#define GPIO_BTN_R1         GPIO_NUM_21     // Next hotbar item

#define GPIO_BTN_CROSS      GPIO_NUM_19     // unused (TFT MOSI)
#define GPIO_BTN_CIRCLE     GPIO_NUM_0      // TTGO button: Jump / A
#define GPIO_BTN_TRIANGLE   GPIO_NUM_17     // Inventory / X
#define GPIO_BTN_SQUARE     GPIO_NUM_18     // unused (TFT SCLK)

#define GPIO_BTN_HOME       GPIO_NUM_16     // unused (TFT DC)
#define GPIO_BTN_CAPTURE    GPIO_NUM_4      // unused (TFT backlight)

// Move stock LED pins away from GPIO0 (TTGO BOOT/JUMP) and UART.
#define GPIO_LED_SYNC_BLE   GPIO_NUM_26
#define GPIO_LED_SYNC       GPIO_NUM_27

// Stock Sync is GPIO15, now Place/Use. Sync task is disabled in the patch.
#define GPIO_BTN_SYNC       GPIO_NUM_15

#define ADC_BATTERY_LEVEL  ADC2_CHANNEL_2

extern uint64_t PIN_BIT_MASK;
void setup_gpios();

#endif
'@
Set-Content -Path (Join-Path $root "components\Common\include\GPIOs.h") -Value $gpioHeader -Encoding ASCII

# Select the Pro Controller profile and analog joystick path.
$parameters = @'
#ifndef PARAMETERS_H
#define PARAMETERS_H

enum JOYSTICK_TYPE_E { PRO_J = 1, N64_J = 2 };
enum TRIGGER_TYPE_E { DIGITAL = 0, ANALOG = 1 };
enum CONTROLLER_TYPE_E { RETROBLUE = 0, BLEGAMEPAD = 1 };
enum PRIMARY_CONTROLLER_E { PRO = 0x03, NES = 0x09, SNES = 0x0B, N64 = 0x0C };

#define PRIMARY_CONTROLLER      PRO
#define JOYSTICK_TYPE          PRO_J

#if PRIMARY_CONTROLLER == N64
  #define SECONDARY_CONTROLLER 0x11
#else
  #define SECONDARY_CONTROLLER 0x02
#endif

#define RBS_REVERSE_AXIS_LX false
#define RBS_REVERSE_AXIS_LY true
#define RBS_REVERSE_AXIS_RX true
#define RBS_REVERSE_AXIS_RY true

#define RBS_N64_REVERSE_AXIS_LX false
#define RBS_N64_REVERSE_AXIS_LY false

#define BLE_REVERSE_AXIS_LX false
#define BLE_REVERSE_AXIS_LY false
#define BLE_REVERSE_AXIS_RX true
#define BLE_REVERSE_AXIS_RY true

#define BLE_N64_REVERSE_AXIS_LX false
#define BLE_N64_REVERSE_AXIS_LY true

#define TRIGGER_TYPE DIGITAL
#define REPORT_TRIGGERS_AS DIGITAL
#define REVERSE_TRIGGER_L true
#define REVERSE_TRIGGER_R true

#define REPORT_C_RIGHT_AS_BUTTON true
#define REPORT_C_LEFT_AS_BUTTON true
#define REPORT_C_UP_AS_BUTTON true
#define REPORT_C_DOWN_AS_BUTTON true

#endif
'@
Set-Content -Path (Join-Path $root "components\Common\include\Parameters.h") -Value $parameters -Encoding ASCII

# Configure only the physical button pins used by this build.
$buttonsPath = Join-Path $root "components\Common\include\Buttons.h"
$buttonsText = Get-Content -Raw $buttonsPath
$buttonsMask = '#define GPIO_BITMASK_BUTTONS  (1ULL<<GPIO_BTN_CIRCLE) | (1ULL<<GPIO_BTN_TRIANGLE) | (1ULL<<GPIO_BTN_L1) | (1ULL<<GPIO_BTN_R1) | (1ULL<<GPIO_BTN_L2) | (1ULL<<GPIO_BTN_R2) | (1ULL<<GPIO_BTN_L3)'
$buttonsText = [regex]::Replace($buttonsText, '(?m)^#define GPIO_BITMASK_BUTTONS.*$', $buttonsMask)
$triggersMask = $buttonsMask -replace '^#define GPIO_BITMASK_BUTTONS', '#define GPIO_BITMASK_TRIGGERS'
$buttonsText = [regex]::Replace($buttonsText, '(?m)^#define GPIO_BITMASK_TRIGGERS.*', $triggersMask)
Set-Content -Path $buttonsPath -Value $buttonsText -Encoding ASCII

# The custom joystick uses only ADC1 channels 4 and 5. Do not configure
# channel 7/GPIO35 as an ADC input because GPIO35 is the TTGO mode button.
$gpioCppPath = Join-Path $root "components\Common\GPIOs.cpp"
$gpioCpp = Get-Content -Raw $gpioCppPath
$gpioCpp = $gpioCpp.Replace('        adc1_config_channel_atten(ADC_STICK_RX, ADC_ATTEN_DB_11);', '        // Right-stick ADC unused in this single-stick build.')
$gpioCpp = $gpioCpp.Replace('        adc1_config_channel_atten(ADC_STICK_RY, ADC_ATTEN_DB_11);', '        // GPIO35 is the TTGO camera-mode button, not a right-stick ADC.')
Set-Content -Path $gpioCppPath -Value $gpioCpp -Encoding ASCII

# Add calibrated analog input + TTGO GPIO35 mode switch to RetroBlue.
$retroPath = Join-Path $root "components\retroblue_api\retroblue_main.cpp"
$retro = Get-Content -Raw $retroPath

$helper = @'
#include "retroblue_main.h"
#include "Joysticks.h"

static volatile bool cameraMode = false;
static int stickCenterX = 2048;
static int stickCenterY = 2048;

static bool pressed(gpio_num_t pin)
{
    return gpio_get_level(pin) == 0;
}

static int sampleAxis(adc1_channel_t channel)
{
    int total = 0;
    for (int i = 0; i < 8; ++i)
        total += adc1_get_raw(channel);
    return total / 8;
}

static uint16_t scaleAxis(int raw, int center, bool invert)
{
    const int deadzone = 260;
    long value = 2048;

    if (raw > center + deadzone) {
        int span = 4095 - center - deadzone;
        if (span < 1) span = 1;
        value = 2048 + ((long)(raw - center - deadzone) * 2047L) / span;
    } else if (raw < center - deadzone) {
        int span = center - deadzone;
        if (span < 1) span = 1;
        value = 2048 - ((long)(center - raw - deadzone) * 2048L) / span;
    }

    if (value < 0) value = 0;
    if (value > 4095) value = 4095;
    if (invert) value = 4095 - value;
    return (uint16_t)value;
}

static void calibrateJoystick()
{
    long xTotal = 0;
    long yTotal = 0;
    for (int i = 0; i < 64; ++i) {
        xTotal += adc1_get_raw(ADC_STICK_LX);
        yTotal += adc1_get_raw(ADC_STICK_LY);
        vTaskDelay(pdMS_TO_TICKS(2));
    }
    stickCenterX = xTotal / 64;
    stickCenterY = yTotal / 64;
    ESP_LOGI("TTGO-Minecraft", "Joystick center X=%d Y=%d; keep stick centered at boot",
             stickCenterX, stickCenterY);
}

static void camera_mode_task(void *pvParameters)
{
    // TTGO T-Display Button 1 is GPIO35. It is input-only and has a
    // board-level pull-up, so do not enable an internal pull-up.
    gpio_config_t modeConfig = {};
    modeConfig.pin_bit_mask = 1ULL << GPIO_NUM_35;
    modeConfig.mode = GPIO_MODE_INPUT;
    modeConfig.pull_up_en = GPIO_PULLUP_DISABLE;
    modeConfig.pull_down_en = GPIO_PULLDOWN_DISABLE;
    modeConfig.intr_type = GPIO_INTR_DISABLE;
    gpio_config(&modeConfig);

    int lastReading = gpio_get_level(GPIO_NUM_35);
    int stableState = lastReading;
    TickType_t lastChange = xTaskGetTickCount();

    while (true) {
        int reading = gpio_get_level(GPIO_NUM_35);
        TickType_t now = xTaskGetTickCount();

        if (reading != lastReading)
            lastChange = now;

        if ((now - lastChange) >= pdMS_TO_TICKS(35) && reading != stableState) {
            stableState = reading;
            if (stableState == 0) {
                cameraMode = !cameraMode;
                ESP_LOGI("TTGO-Minecraft", "Joystick mode: %s",
                         cameraMode ? "CAMERA" : "MOVEMENT");
            }
        }

        lastReading = reading;
        vTaskDelay(pdMS_TO_TICKS(5));
    }
}

uint32_t regread = 0;
int countx = 0;
int county = 0;
int pot_x = 0;
int pot_y = 0;
uint16_t joystick64_x = JOYSTICK_CEN;
uint16_t joystick64_y = JOYSTICK_CEN;
const char* TAG = "joystick_n64_task";
void handleEncoderX(void * pvParameters)
{
    if (gpio_get_level(GPIO_ENCODER_IX) == gpio_get_level(GPIO_ENCODER_QX))
        countx++;
    else
        countx--;
    
    if (countx > N64_JOYSTICK_MAX)
        countx = N64_JOYSTICK_MAX;

    if (countx < N64_JOYSTICK_MIN)
        countx = N64_JOYSTICK_MIN;
}

void handleEncoderY(void * pvParameters)
{
    if (gpio_get_level(GPIO_ENCODER_IY) == gpio_get_level(GPIO_ENCODER_QY))
        county++;
    else
        county--;

    if (county > N64_JOYSTICK_MAX)
        county = N64_JOYSTICK_MAX;

    if (county < N64_JOYSTICK_MIN)
        county = N64_JOYSTICK_MIN;
}

void button_task()
{
    // TTGO + custom buttons are all active-low.
    // GPIO0 = onboard BOOT button (Jump/A)
    // GPIO35 = camera/movement toggle, handled by camera_mode_task
    // GPIO12 = Mine/ZR, GPIO15 = Place/ZL, GPIO17 = Inventory/X
    // GPIO22 = previous hotbar/L, GPIO21 = next hotbar/R
    // GPIO25 = joystick click/Sprint

    g_button_data.d_up = 0;
    g_button_data.d_down = 0;
    g_button_data.d_left = 0;
    g_button_data.d_right = 0;

    g_button_data.b_right = pressed(GPIO_NUM_0);   // Switch A: Jump
    g_button_data.b_down = 0;                     // Switch B: unused
    g_button_data.b_up = pressed(GPIO_NUM_17);     // Switch X: Inventory
    g_button_data.b_left = 0;                     // Switch Y: unused

    g_button_data.t_l = pressed(GPIO_NUM_22);      // L: Previous hotbar item
    g_button_data.t_r = pressed(GPIO_NUM_21);      // R: Next hotbar item
    g_button_data.t_zl = pressed(GPIO_NUM_15);    // ZL: Place / Use
    g_button_data.t_zr = pressed(GPIO_NUM_12);     // ZR: Mine / Attack

    g_button_data.b_start = 0;                     // Plus: not assigned
    g_button_data.b_select = 0;                    // Minus: not assigned
    g_button_data.b_capture = 0;
    g_button_data.b_home = 0;

    g_button_data.sb_left = pressed(GPIO_NUM_25);  // L3: Sprint
    g_button_data.sb_right = 0;
    g_button_data.set = 1;
}

void stick_task()
{
    uint16_t x = scaleAxis(sampleAxis(ADC_STICK_LX), stickCenterX, false);
    uint16_t y = scaleAxis(sampleAxis(ADC_STICK_LY), stickCenterY, true);

    if (cameraMode) {
        g_stick_data.lsx = ANALOG_CENTER;
        g_stick_data.lsy = ANALOG_CENTER;
        g_stick_data.rsx = x;
        g_stick_data.rsy = y;
    } else {
        g_stick_data.lsx = x;
        g_stick_data.lsy = y;
        g_stick_data.rsx = ANALOG_CENTER;
        g_stick_data.rsy = ANALOG_CENTER;
    }
}
'@

# Replace the original custom-input functions and initialization safely.
$prefixPattern = '(?s)^#include "retroblue_main\.h"\s*#include "Joysticks\.h".*?(?=void sync_button_task)'
$retro = [regex]::Replace($retro, $prefixPattern, $helper, 1)
$initFunction = @'
void retroblue_init()
{
    setup_gpios();
    initFlashSwitch();
    calibrateJoystick();

    rb_register_button_callback(button_task);
    rb_register_stick_callback(stick_task);

    // No stock Sync task: GPIO15 is our ZL/Place button.
    xTaskCreatePinnedToCore(camera_mode_task, "camera_mode_task",
                            2048, NULL, 1, NULL, 0);

    if (rb_api_startController() == RB_OK)
        setLed();
}
'@
$retro = [regex]::Replace($retro, '(?s)void retroblue_init\(\)\s*\{.*\}\s*$', $initFunction, 1)
Set-Content -Path $retroPath -Value $retro -Encoding ASCII

# Force the Switch/RetroBlue protocol core.
$mainCpp = @'
#include "main.h"

extern "C" void app_main()
{
    retroblue_init();
}
'@
Set-Content -Path (Join-Path $root "main\main.cpp") -Value $mainCpp -Encoding ASCII

Write-Host "TTGO Minecraft input patch applied." -ForegroundColor Green
Write-Host "Controller mode: Nintendo Switch Pro Controller (RetroBlue)"
Write-Host "Joystick: GPIO32/33, click GPIO25; TTGO GPIO0=Jump, GPIO35=mode toggle"
Write-Host "Buttons: GPIO12=Mine, GPIO15=Place, GPIO17=Inventory, GPIO22=Prev, GPIO21=Next"
Write-Host "Keep the joystick centered during power-up for center calibration."
Write-Host "GPIO0 is BOOT: do not hold it while resetting/uploading."
Write-Host "GPIO12 and GPIO15 are ESP32 strapping pins; avoid external pull-ups and test boot."
Write-Host "This patch is source-level and has not been compiled/flashed on your board."
, $triggersMask)
Set-Content -Path $buttonsPath -Value $buttonsText -Encoding ASCII

# The custom joystick uses only ADC1 channels 4 and 5. Do not configure
# channel 7/GPIO35 as an ADC input because GPIO35 is the TTGO mode button.
$gpioCppPath = Join-Path $root "components\Common\GPIOs.cpp"
$gpioCpp = Get-Content -Raw $gpioCppPath
$gpioCpp = $gpioCpp.Replace('        adc1_config_channel_atten(ADC_STICK_RX, ADC_ATTEN_DB_11);', '        // Right-stick ADC unused in this single-stick build.')
$gpioCpp = $gpioCpp.Replace('        adc1_config_channel_atten(ADC_STICK_RY, ADC_ATTEN_DB_11);', '        // GPIO35 is the TTGO camera-mode button, not a right-stick ADC.')
Set-Content -Path $gpioCppPath -Value $gpioCpp -Encoding ASCII

# Add calibrated analog input + TTGO GPIO35 mode switch to RetroBlue.
$retroPath = Join-Path $root "components\retroblue_api\retroblue_main.cpp"
$retro = Get-Content -Raw $retroPath

$helper = @'
#include "retroblue_main.h"
#include "Joysticks.h"

static volatile bool cameraMode = false;
static int stickCenterX = 2048;
static int stickCenterY = 2048;

static bool pressed(gpio_num_t pin)
{
    return gpio_get_level(pin) == 0;
}

static int sampleAxis(adc1_channel_t channel)
{
    int total = 0;
    for (int i = 0; i < 8; ++i)
        total += adc1_get_raw(channel);
    return total / 8;
}

static uint16_t scaleAxis(int raw, int center, bool invert)
{
    const int deadzone = 260;
    long value = 2048;

    if (raw > center + deadzone) {
        int span = 4095 - center - deadzone;
        if (span < 1) span = 1;
        value = 2048 + ((long)(raw - center - deadzone) * 2047L) / span;
    } else if (raw < center - deadzone) {
        int span = center - deadzone;
        if (span < 1) span = 1;
        value = 2048 - ((long)(center - raw - deadzone) * 2048L) / span;
    }

    if (value < 0) value = 0;
    if (value > 4095) value = 4095;
    if (invert) value = 4095 - value;
    return (uint16_t)value;
}

static void calibrateJoystick()
{
    long xTotal = 0;
    long yTotal = 0;
    for (int i = 0; i < 64; ++i) {
        xTotal += adc1_get_raw(ADC_STICK_LX);
        yTotal += adc1_get_raw(ADC_STICK_LY);
        vTaskDelay(pdMS_TO_TICKS(2));
    }
    stickCenterX = xTotal / 64;
    stickCenterY = yTotal / 64;
    ESP_LOGI("TTGO-Minecraft", "Joystick center X=%d Y=%d; keep stick centered at boot",
             stickCenterX, stickCenterY);
}

static void camera_mode_task(void *pvParameters)
{
    // TTGO T-Display Button 1 is GPIO35. It is input-only and has a
    // board-level pull-up, so do not enable an internal pull-up.
    gpio_config_t modeConfig = {};
    modeConfig.pin_bit_mask = 1ULL << GPIO_NUM_35;
    modeConfig.mode = GPIO_MODE_INPUT;
    modeConfig.pull_up_en = GPIO_PULLUP_DISABLE;
    modeConfig.pull_down_en = GPIO_PULLDOWN_DISABLE;
    modeConfig.intr_type = GPIO_INTR_DISABLE;
    gpio_config(&modeConfig);

    int lastReading = gpio_get_level(GPIO_NUM_35);
    int stableState = lastReading;
    TickType_t lastChange = xTaskGetTickCount();

    while (true) {
        int reading = gpio_get_level(GPIO_NUM_35);
        TickType_t now = xTaskGetTickCount();

        if (reading != lastReading)
            lastChange = now;

        if ((now - lastChange) >= pdMS_TO_TICKS(35) && reading != stableState) {
            stableState = reading;
            if (stableState == 0) {
                cameraMode = !cameraMode;
                ESP_LOGI("TTGO-Minecraft", "Joystick mode: %s",
                         cameraMode ? "CAMERA" : "MOVEMENT");
            }
        }

        lastReading = reading;
        vTaskDelay(pdMS_TO_TICKS(5));
    }
}

uint32_t regread = 0;
int countx = 0;
int county = 0;
int pot_x = 0;
int pot_y = 0;
uint16_t joystick64_x = JOYSTICK_CEN;
uint16_t joystick64_y = JOYSTICK_CEN;
const char* TAG = "joystick_n64_task";
void handleEncoderX(void * pvParameters)
{
    if (gpio_get_level(GPIO_ENCODER_IX) == gpio_get_level(GPIO_ENCODER_QX))
        countx++;
    else
        countx--;
    
    if (countx > N64_JOYSTICK_MAX)
        countx = N64_JOYSTICK_MAX;

    if (countx < N64_JOYSTICK_MIN)
        countx = N64_JOYSTICK_MIN;
}

void handleEncoderY(void * pvParameters)
{
    if (gpio_get_level(GPIO_ENCODER_IY) == gpio_get_level(GPIO_ENCODER_QY))
        county++;
    else
        county--;

    if (county > N64_JOYSTICK_MAX)
        county = N64_JOYSTICK_MAX;

    if (county < N64_JOYSTICK_MIN)
        county = N64_JOYSTICK_MIN;
}

void button_task()
{
    // TTGO + custom buttons are all active-low.
    // GPIO0 = onboard BOOT button (Jump/A)
    // GPIO35 = camera/movement toggle, handled by camera_mode_task
    // GPIO12 = Mine/ZR, GPIO15 = Place/ZL, GPIO17 = Inventory/X
    // GPIO22 = previous hotbar/L, GPIO21 = next hotbar/R
    // GPIO25 = joystick click/Sprint

    g_button_data.d_up = 0;
    g_button_data.d_down = 0;
    g_button_data.d_left = 0;
    g_button_data.d_right = 0;

    g_button_data.b_right = pressed(GPIO_NUM_0);   // Switch A: Jump
    g_button_data.b_down = 0;                     // Switch B: unused
    g_button_data.b_up = pressed(GPIO_NUM_17);     // Switch X: Inventory
    g_button_data.b_left = 0;                     // Switch Y: unused

    g_button_data.t_l = pressed(GPIO_NUM_22);      // L: Previous hotbar item
    g_button_data.t_r = pressed(GPIO_NUM_21);      // R: Next hotbar item
    g_button_data.t_zl = pressed(GPIO_NUM_15);    // ZL: Place / Use
    g_button_data.t_zr = pressed(GPIO_NUM_12);     // ZR: Mine / Attack

    g_button_data.b_start = 0;                     // Plus: not assigned
    g_button_data.b_select = 0;                    // Minus: not assigned
    g_button_data.b_capture = 0;
    g_button_data.b_home = 0;

    g_button_data.sb_left = pressed(GPIO_NUM_25);  // L3: Sprint
    g_button_data.sb_right = 0;
    g_button_data.set = 1;
}

void stick_task()
{
    uint16_t x = scaleAxis(sampleAxis(ADC_STICK_LX), stickCenterX, false);
    uint16_t y = scaleAxis(sampleAxis(ADC_STICK_LY), stickCenterY, true);

    if (cameraMode) {
        g_stick_data.lsx = ANALOG_CENTER;
        g_stick_data.lsy = ANALOG_CENTER;
        g_stick_data.rsx = x;
        g_stick_data.rsy = y;
    } else {
        g_stick_data.lsx = x;
        g_stick_data.lsy = y;
        g_stick_data.rsx = ANALOG_CENTER;
        g_stick_data.rsy = ANALOG_CENTER;
    }
}
'@

# Replace the original custom-input functions and initialization safely.
$prefixPattern = '(?s)^#include "retroblue_main\.h"\s*#include "Joysticks\.h".*?(?=void sync_button_task)'
$retro = [regex]::Replace($retro, $prefixPattern, $helper, 1)
$initFunction = @'
void retroblue_init()
{
    setup_gpios();
    initFlashSwitch();
    calibrateJoystick();

    rb_register_button_callback(button_task);
    rb_register_stick_callback(stick_task);

    // No stock Sync task: GPIO15 is our ZL/Place button.
    xTaskCreatePinnedToCore(camera_mode_task, "camera_mode_task",
                            2048, NULL, 1, NULL, 0);

    if (rb_api_startController() == RB_OK)
        setLed();
}
'@
$retro = [regex]::Replace($retro, '(?s)void retroblue_init\(\)\s*\{.*\}\s*$', $initFunction, 1)
Set-Content -Path $retroPath -Value $retro -Encoding ASCII

# Force the Switch/RetroBlue protocol core.
$mainCpp = @'
#include "main.h"

extern "C" void app_main()
{
    retroblue_init();
}
'@
Set-Content -Path (Join-Path $root "main\main.cpp") -Value $mainCpp -Encoding ASCII

Write-Host "TTGO Minecraft input patch applied." -ForegroundColor Green
Write-Host "Controller mode: Nintendo Switch Pro Controller (RetroBlue)"
Write-Host "Joystick: GPIO32/33, click GPIO25; TTGO GPIO0=Jump, GPIO35=mode toggle"
Write-Host "Buttons: GPIO12=Mine, GPIO15=Place, GPIO17=Inventory, GPIO22=Prev, GPIO21=Next"
Write-Host "Keep the joystick centered during power-up for center calibration."
Write-Host "GPIO0 is BOOT: do not hold it while resetting/uploading."
Write-Host "GPIO12 and GPIO15 are ESP32 strapping pins; avoid external pull-ups and test boot."
Write-Host "This patch is source-level and has not been compiled/flashed on your board."
