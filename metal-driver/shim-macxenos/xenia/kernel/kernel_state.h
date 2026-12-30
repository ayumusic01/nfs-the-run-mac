// Stand-in for the emulator's kernel, exposing what its graphics module uses.
#ifndef XENIA_KERNEL_KERNEL_STATE_H_
#define XENIA_KERNEL_KERNEL_STATE_H_

#include <cstdint>

#include "xenia/cpu/processor.h"
#include "xenia/emulator.h"
#include "xenia/gpu_host.h"
#include "xenia/kernel/user_module.h"
#include "xenia/kernel/xthread.h"
#include "xenia/memory.h"

namespace xe {
namespace kernel {

enum X_CONFIG_CATEGORY : uint16_t {
  XCONFIG_USER_CATEGORY = 0x03,
};
constexpr uint16_t XCONFIG_USER_AV_COMPOSITE_SCREENSZ = 0x13;

struct Resolution {
  uint16_t width_, height_;
  explicit Resolution(uint32_t value)
      : width_(uint16_t(value >> 16)), height_(uint16_t(value)) {}
};

class XConfigStub {
 public:
  template <typename T>
  T ReadSetting(X_CONFIG_CATEGORY category, uint16_t setting_id) const {
    // 1280x720 in the guest's packed resolution encoding.
    return static_cast<T>((1280u << 16) | 720u);
  }
};

class KernelState {
 public:
  explicit KernelState(Memory* memory) : memory_(memory), processor_(memory) {}
  Memory* memory() const { return memory_; }
  cpu::Processor* processor() { return &processor_; }
  Emulator* emulator() const { return nullptr; }
  bool is_title_open() const { return gpu_host()->IsTitleOpen(); }
  uint32_t GetIdleProcess() const { return 0; }
  UserModule* GetExecutableModule() { return &module_; }
  const XConfigStub* xconfig() const { return &xconfig_; }
  void EmulateCPInterruptDPC(uint32_t interrupt_callback, uint32_t interrupt_callback_data,
                             uint32_t source, uint32_t cpu) {
    gpu_host()->RaiseGraphicsInterrupt(source, cpu);
  }

 private:
  Memory* memory_;
  cpu::Processor processor_;
  UserModule module_;
  XConfigStub xconfig_;
};

}  // namespace kernel
}  // namespace xe

#endif  // XENIA_KERNEL_KERNEL_STATE_H_
