#include "sysfs_utils.h"

#include <cerrno>
#include <charconv>
#include <fcntl.h>
#include <unistd.h>

namespace qs::sysfs {

FdHandle::~FdHandle() {
    reset();
}

FdHandle::FdHandle(FdHandle &&other) noexcept : m_fd(other.m_fd) {
    other.m_fd = -1;
}

FdHandle &FdHandle::operator=(FdHandle &&other) noexcept {
    if (this != &other) {
        reset();
        m_fd = other.m_fd;
        other.m_fd = -1;
    }
    return *this;
}

void FdHandle::reset(int newFd) noexcept {
    if (m_fd >= 0) {
        ::close(m_fd);
    }
    m_fd = newFd;
}

FdHandle openReadOnly(const std::string &path) {
    return FdHandle(::open(path.c_str(), O_RDONLY | O_CLOEXEC));
}

std::string_view readFd(int fd, std::span<char> buf) {
    if (fd < 0 || buf.empty()) return {};
    if (::lseek(fd, 0, SEEK_SET) < 0) return {};
    size_t total = 0;
    const size_t cap = buf.size();
    while (total < cap) {
        const ssize_t n = ::read(fd, buf.data() + total, cap - total);
        if (n < 0) {
            if (errno == EINTR) continue;
            break;
        }
        if (n == 0) break;
        total += static_cast<size_t>(n);
    }
    return {buf.data(), total};
}

std::string readFileSmall(const std::string &path) {
    FdHandle fd = openReadOnly(path);
    if (!fd) return {};
    char buf[512];
    std::string_view sv = trimView(readFd(fd.get(), buf));
    return std::string(sv);
}

std::string_view trimView(std::string_view sv) {
    while (!sv.empty() && (sv.front() == ' ' || sv.front() == '\t' || sv.front() == '\r' || sv.front() == '\n')) {
        sv.remove_prefix(1);
    }
    while (!sv.empty() && (sv.back() == ' ' || sv.back() == '\t' || sv.back() == '\r' || sv.back() == '\n')) {
        sv.remove_suffix(1);
    }
    return sv;
}

bool parseInt64(std::string_view sv, int64_t &out) {
    sv = trimView(sv);
    if (sv.empty()) return false;
    auto [ptr, ec] = std::from_chars(sv.data(), sv.data() + sv.size(), out);
    return ec == std::errc{};
}

bool parseDouble(std::string_view sv, double &out) {
    sv = trimView(sv);
    if (sv.empty()) return false;
    auto [ptr, ec] = std::from_chars(sv.data(), sv.data() + sv.size(), out);
    return ec == std::errc{};
}

std::string_view findUeventValue(std::string_view content, std::string_view key) {
    size_t pos = 0;
    while (pos < content.size()) {
        const size_t end = content.find('\n', pos);
        const std::string_view line = (end == std::string_view::npos)
            ? content.substr(pos)
            : content.substr(pos, end - pos);
        if (line.size() > key.size() && line.substr(0, key.size()) == key && line[key.size()] == '=') {
            return trimView(line.substr(key.size() + 1));
        }
        if (end == std::string_view::npos) break;
        pos = end + 1;
    }
    return {};
}

} // namespace qs::sysfs
