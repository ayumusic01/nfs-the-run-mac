These two XAM hooks are DISABLED and must NOT be re-enabled.

- skip_autolog.cpp: XamShowSigninUI is never called by nfs.splash.xex / nfs.main.xex.
- local_profile.cpp: forging SignedInLocally + X_USER_SIGNIN_INFO broke ReXGlue's
  own Autolog flow; the title stalled on the logo animation forever. With the
  stock ReXGlue XAM implementation, the game shows "連接到Autolog伺服器..." and
  then enters the Traditional Chinese main menu by itself.

Only guest_events.h + main_fixes.cpp / splash_fixes.cpp are active.
