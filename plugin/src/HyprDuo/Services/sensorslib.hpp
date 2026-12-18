#pragma once

#include <optional>

namespace hyprduo::shell::services::sensorslib {

void ensureInit();

[[nodiscard]] std::optional<double> cpuPackageTemp();
[[nodiscard]] std::optional<double> gpuPciAverageTemp();

} // namespace hyprduo::shell::services::sensorslib
