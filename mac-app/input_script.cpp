// Scripted gamepad for the macOS test build.
//
// Key presses posted to the window need it focused, and other programs (or other test sessions)
// can take the focus between a check and a press. When the environment variable NFSRUN_INPUT
// names a file, this attaches a virtual SDL gamepad instead and plays the file: every 50 ms it
// takes the file's lines and deletes it. One command per line:
//
//   <control> <seconds>     hold a control, then release it (seconds default to 0.08)
//   wait <seconds>          do nothing
//
// Controls: a b x y lb rb lt rt back start up down left right (D-pad), l3 r3,
// stick-up stick-down stick-left stick-right (left stick),
// look-up look-down look-left look-right (right stick).

#include <SDL3/SDL.h>

#include <chrono>
#include <cstdio>
#include <cstdlib>
#include <fstream>
#include <sstream>
#include <string>
#include <thread>

namespace {

struct Control {
  const char* name;
  int button;  // SDL_GamepadButton, or -1
  int axis;    // SDL_GamepadAxis, or -1
  int value;   // axis value while held
};

// SDL_SetJoystickVirtualButton / Axis take raw joystick indices, not
// SDL_GamepadButton / SDL_GamepadAxis enum values. For a virtual joystick SDL
// uses its default gamepad mapping:
// a:b0 b:b1 x:b2 y:b3 back:b4 guide:b5 start:b6 leftstick:b7 rightstick:b8
// leftshoulder:b9 rightshoulder:b10 dpup:b11 dpdown:b12 dpleft:b13 dpright:b14
// leftx:a0 lefty:a1 rightx:a2 righty:a3 lefttrigger:a4 righttrigger:a5
constexpr Control kControls[] = {
    {"a", 0, -1, 0},
    {"b", 1, -1, 0},
    {"x", 2, -1, 0},
    {"y", 3, -1, 0},
    {"back", 4, -1, 0},
    {"start", 6, -1, 0},
    {"l3", 7, -1, 0},
    {"r3", 8, -1, 0},
    {"lb", 9, -1, 0},
    {"rb", 10, -1, 0},
    {"up", 11, -1, 0},
    {"down", 12, -1, 0},
    {"left", 13, -1, 0},
    {"right", 14, -1, 0},
    {"lt", -1, 4, SDL_JOYSTICK_AXIS_MAX},
    {"rt", -1, 5, SDL_JOYSTICK_AXIS_MAX},
    {"stick-up", -1, 1, SDL_JOYSTICK_AXIS_MIN},
    {"stick-down", -1, 1, SDL_JOYSTICK_AXIS_MAX},
    {"stick-left", -1, 0, SDL_JOYSTICK_AXIS_MIN},
    {"stick-right", -1, 0, SDL_JOYSTICK_AXIS_MAX},
    {"look-up", -1, 3, SDL_JOYSTICK_AXIS_MIN},
    {"look-down", -1, 3, SDL_JOYSTICK_AXIS_MAX},
    {"look-left", -1, 2, SDL_JOYSTICK_AXIS_MIN},
    {"look-right", -1, 2, SDL_JOYSTICK_AXIS_MAX},
};

void Sleep(double seconds) {
  std::this_thread::sleep_for(std::chrono::duration<double>(seconds));
}

void Play(SDL_Joystick* pad, const std::string& script) {
  std::istringstream lines(script);
  std::string line;
  while (std::getline(lines, line)) {
    std::istringstream words(line);
    std::string name;
    double seconds = 0.08;
    if (!(words >> name)) {
      continue;
    }
    words >> seconds;
    if (name == "wait") {
      Sleep(seconds);
      continue;
    }
    const Control* control = nullptr;
    for (const Control& candidate : kControls) {
      if (name == candidate.name) {
        control = &candidate;
      }
    }
    if (!control) {
      std::fprintf(stderr, "input script: unknown control '%s'\n", name.c_str());
      continue;
    }
    if (control->button >= 0) {
      SDL_SetJoystickVirtualButton(pad, control->button, true);
      Sleep(seconds);
      SDL_SetJoystickVirtualButton(pad, control->button, false);
    } else {
      SDL_SetJoystickVirtualAxis(pad, control->axis, static_cast<Sint16>(control->value));
      Sleep(seconds);
      SDL_SetJoystickVirtualAxis(pad, control->axis, 0);
    }
    Sleep(0.05);
  }
}

}  // namespace

void StartInputScript() {
  const char* file = std::getenv("NFSRUN_INPUT");
  if (!file || !*file) {
    return;
  }
  SDL_SetHint(SDL_HINT_JOYSTICK_ALLOW_BACKGROUND_EVENTS, "1");
  SDL_VirtualJoystickDesc description;
  SDL_INIT_INTERFACE(&description);
  description.type = SDL_JOYSTICK_TYPE_GAMEPAD;
  description.naxes = SDL_GAMEPAD_AXIS_COUNT;
  description.nbuttons = SDL_GAMEPAD_BUTTON_COUNT;
  description.name = "NFS The Run Script Gamepad";
  description.vendor_id = 0x045e;    // Microsoft Xbox 360 Controller
  description.product_id = 0x028e;
  const SDL_JoystickID id = SDL_AttachVirtualJoystick(&description);
  SDL_Joystick* pad = id ? SDL_OpenJoystick(id) : nullptr;
  if (!pad) {
    std::fprintf(stderr, "input script: no virtual gamepad: %s\n", SDL_GetError());
    return;
  }
  std::fprintf(stderr, "input script: reading %s\n", file);
  if (SDL_Gamepad* gp = SDL_OpenGamepad(id)) {
    std::fprintf(stderr, "input script: gamepad mapping: %s\n",
                 SDL_GetGamepadMapping(gp) ? SDL_GetGamepadMapping(gp) : "(none)");
  } else {
    std::fprintf(stderr, "input script: not recognized as a gamepad: %s\n", SDL_GetError());
  }
  std::thread([pad, path = std::string(file)] {
    for (;;) {
      std::ifstream in(path);
      if (in) {
        std::stringstream text;
        text << in.rdbuf();
        in.close();
        std::remove(path.c_str());
        std::fprintf(stderr, "input script: playing %zu bytes from %s\n",
                     text.str().size(), path.c_str());
        Play(pad, text.str());
      }
      Sleep(0.05);
    }
  }).detach();
}
