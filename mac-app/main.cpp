// Windowed macOS host for the same translated code, for testing without a phone.

#include <rex/app/title_app.h>
#include <SDL3/SDL.h>

#include "generated/default/nfsrun_init.h"
#include "renderer_options.h"

void StartInputScript();  // input_script.cpp

class NfsrunApp : public rex::app::TitleApp {
 public:
  NfsrunApp() : TitleApp("nfsrun", kPPCImageConfig) {
    // NFSRUN_BACKGROUND_SHADERS=1 or 0 stands for the switch in the iOS app's settings.
    const char* background = std::getenv("NFSRUN_BACKGROUND_SHADERS");
    nfsrun::ConfigureShaders(background ? *background == '1' : nfsrun::kBackgroundByDefault);
  }

 protected:
  rex::Result<void> OnInit() override {
    ApplyWindowTitle();
    return TitleApp::OnInit();
  }

  rex::Result<void> OnTitleLaunch(rex::kernel::TitleRuntime& title) override {
    ApplyWindowTitle();
    StartInputScript();
    return TitleApp::OnTitleLaunch(title);
  }

 private:
  static void ApplyWindowTitle() {
    // ReXGlue names the window after the app name plus its build tag; the
    // localized title is set on the SDL window once it exists.
    int count = 0;
    SDL_Window** windows = SDL_GetWindows(&count);
    if (windows && count > 0) {
      SDL_SetWindowTitle(windows[0], "极品飞车16:亡命狂飙(繁体中文版)");
    }
    SDL_free(windows);
  }
};

REX_TITLE_APP(NfsrunApp)
