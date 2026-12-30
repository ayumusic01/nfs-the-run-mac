// Skip the Xbox Live / Autolog sign-in UI for offline native builds.
// XamShowSigninUI is imported by both nfs.splash.xex and nfs.main.xex (XAM ordinal 0x2BC).
// Returning S_OK (0) without displaying the UI lets the title continue in offline mode.
//
// If the game still waits for a signed-in profile after this hook, XamUserGetSigninState
// (XAM ordinal 0x210) can be hooked to report XUserSigninState_SignedInLocally.

#include <rex/ppc/hook.h>

REX_HOOK_RAW(__imp__XamShowSigninUI) {
  ctx.r3.u64 = 0;  // HRESULT S_OK
}
