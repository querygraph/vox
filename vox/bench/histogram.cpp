// Full application control. Each leaf has four independent accumulators
// so a run of identical bytes does not serialize all the increments.
#include <algorithm>
#include <array>
#include <cstdint>
#include <cstdio>
#include <fstream>
#include <memory>
#include <string>
#include <thread>

using Byte = unsigned char;
using Counts = std::array<std::uint64_t, 256>;

static void add(Counts& result, const Counts& other) {
  for (std::size_t i = 0; i < result.size(); ++i) result[i] += other[i];
}

static Counts count(const Byte* input, std::size_t n, unsigned jobs) {
  if (jobs == 1) {
    Counts a{}, b{}, c{}, d{};
    std::size_t i = 0;
    for (; n - i >= 4; i += 4) {
      ++a[input[i]];
      ++b[input[i+1]];
      ++c[input[i+2]];
      ++d[input[i+3]];
    }
    for (; i < n; ++i) ++a[input[i]];
    add(a, b);
    add(c, d);
    add(a, c);
    return a;
  }
  const auto left_jobs = jobs / 2;
  const auto left = n / jobs * left_jobs + std::min<std::size_t>(n % jobs, left_jobs);
  Counts a;
  std::thread worker([&] { a = count(input, left, left_jobs); });
  auto b = count(input + left, n - left, jobs - left_jobs);
  worker.join();
  add(a, b);
  return a;
}

int main(int argc, char** argv) {
  if (argc != 4) return 2;
  const auto jobs = std::stoul(argv[1]), runs = std::stoul(argv[2]);
  if (jobs < 1 || jobs > UINT32_MAX || runs < 1) return 2;
  std::ifstream file(argv[3], std::ios::binary | std::ios::ate);
  const std::streamoff n = file.tellg();
  if (n < 0) return 1;
  std::unique_ptr<Byte[]> bytes(new Byte[n]);
  file.seekg(0);
  if (!file.read(reinterpret_cast<char*>(bytes.get()), n)) return 1;
  for (unsigned long r = 0; r < runs; ++r) {
    for (auto size : count(bytes.get(), n, static_cast<unsigned>(jobs)))
      std::printf("%llu\n", static_cast<unsigned long long>(size));
  }
}
