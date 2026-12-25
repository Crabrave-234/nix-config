#pragma once

#include <cstdint>
#include <span>
#include <string>
#include <string_view>

namespace qs::sysfs {

class FdHandle {
public:
    FdHandle() = default;
    explicit FdHandle(int fd) : m_fd(fd) {}
    ~FdHandle();

    FdHandle(const FdHandle &) = delete;
    FdHandle &operator=(const FdHandle &) = delete;
    FdHandle(FdHandle &&other) noexcept;
    FdHandle &operator=(FdHandle &&other) noexcept;

    int get() const noexcept { return m_fd; }
    explicit operator bool() const noexcept { return m_fd >= 0; }
    void reset(int newFd = -1) noexcept;

private:
    int m_fd = -1;
};

FdHandle openReadOnly(const std::string &path);
std::string_view readFd(int fd, std::span<char> buf);
std::string readFileSmall(const std::string &path);
std::string_view trimView(std::string_view sv);
bool parseInt64(std::string_view sv, int64_t &out);
bool parseDouble(std::string_view sv, double &out);
std::string_view findUeventValue(std::string_view content, std::string_view key);

} // namespace qs::sysfs
