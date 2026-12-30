// Provide a consistent offline local user profile for NFS: The Run's Autolog flow.
//
// ReXGlue's XAM layer already answers XamUserGetSigninState(0) with 1
// (XUserSigninState_SignedInLocally) and creates the save directory
// user/B13EBABEBABEBABE/4541094A/00000001, but XamUserGetSigninInfo returns an
// error. nfs.main.xex calls XamUserGetSigninInfo at 0x8361C07C during startup;
// with no profile info the Autolog sign-in screen never completes.
//
// These hooks report the same default profile as Xenia (XUID 0xB13EBABEBABEBABE,
// name "User", locally signed in) so the title proceeds offline.

#include <rex/ppc/hook.h>
#include <cstddef>
#include <cstdint>

namespace {

constexpr std::uint64_t kLocalXuid = 0xB13EBABEBABEBABEull;
constexpr std::uint32_t kSignedInLocally = 1;

inline std::uint8_t* GuestPtr(std::uint8_t* base, std::uint32_t addr) {
  const std::uint32_t alias = (addr >= 0xE0000000u) ? 0x1000u : 0u;
  return base + addr + alias;
}

inline void StoreBE32(std::uint8_t* base, std::uint32_t addr, std::uint32_t v) {
  *reinterpret_cast<volatile std::uint32_t*>(GuestPtr(base, addr)) = __builtin_bswap32(v);
}

inline void StoreBE64(std::uint8_t* base, std::uint32_t addr, std::uint64_t v) {
  *reinterpret_cast<volatile std::uint64_t*>(GuestPtr(base, addr)) = __builtin_bswap64(v);
}

}  // namespace

// DWORD XamUserGetSigninState(user_index)
REX_HOOK_RAW(__imp__XamUserGetSigninState) {
  ctx.r3.u64 = (ctx.r3.u32 == 0) ? kSignedInLocally : 0;
}

// HRESULT XamUserGetSigninInfo(user_index, flags, X_USER_SIGNIN_INFO* info)
// struct X_USER_SIGNIN_INFO { be64 xuid; be32 unk08; be32 signin_state;
//                             be32 unk10; be32 unk14; char name[16]; }; // 40 bytes
REX_HOOK_RAW(__imp__XamUserGetSigninInfo) {
  const std::uint32_t user_index = ctx.r3.u32;
  const std::uint32_t info = ctx.r5.u32;
  if (user_index != 0 || info == 0) {
    ctx.r3.u64 = 0x80070525u;  // E_INVALIDARG / no such user
    return;
  }
  std::uint8_t* p = GuestPtr(base, info);
  for (int i = 0; i < 40; ++i) p[i] = 0;
  StoreBE64(base, info + 0, kLocalXuid);
  StoreBE32(base, info + 12, kSignedInLocally);
  const char kName[] = "User";
  for (int i = 0; i < 4; ++i) p[24 + i] = kName[i];
  ctx.r3.u64 = 0;  // S_OK
}

// HRESULT XamUserGetXUID(user_index, type_mask, uint64* xuid_ptr)
REX_HOOK_RAW(__imp__XamUserGetXUID) {
  const std::uint32_t user_index = ctx.r3.u32;
  const std::uint32_t out = ctx.r5.u32;
  if (user_index != 0 || out == 0) {
    ctx.r3.u64 = 0x80070525u;
    return;
  }
  StoreBE64(base, out, kLocalXuid);
  ctx.r3.u64 = 0;  // S_OK
}

// HRESULT XamUserGetName(user_index, char* buffer, uint32 buffer_len)
REX_HOOK_RAW(__imp__XamUserGetName) {
  const std::uint32_t user_index = ctx.r3.u32;
  const std::uint32_t out = ctx.r4.u32;
  std::uint32_t len = ctx.r5.u32;
  if (user_index != 0 || out == 0) {
    ctx.r3.u64 = 0x80070525u;
    return;
  }
  if (len > 16) len = 16;
  const char kName[] = "User";
  std::uint8_t* p = GuestPtr(base, out);
  std::uint32_t i = 0;
  for (; i < 4 && i < len; ++i) p[i] = kName[i];
  if (i < len) p[i] = 0;
  ctx.r3.u64 = 0;  // S_OK
}

// HRESULT XamShowDeviceSelectorUI(...) - accept the default storage device.
REX_HOOK_RAW(__imp__XamShowDeviceSelectorUI) {
  ctx.r3.u64 = 0;  // S_OK
}
