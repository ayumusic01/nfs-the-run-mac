#ifndef XENIA_EMULATOR_H_
#define XENIA_EMULATOR_H_

#include <filesystem>
#include <string>

namespace xe {
class Emulator {
 public:
  const std::string& title_name() const { return title_name_; }
  const std::string& title_version() const { return title_version_; }
  const std::filesystem::path& storage_root() const { return storage_root_; }

 private:
  std::string title_name_;
  std::string title_version_;
  std::filesystem::path storage_root_;
};
}  // namespace xe

#endif  // XENIA_EMULATOR_H_
