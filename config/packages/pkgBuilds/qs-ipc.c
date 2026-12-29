#define _POSIX_C_SOURCE 200809L
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/un.h>
#include <unistd.h>

int main(int argc, char **argv) {
  if (argc < 2 || argv[1][0] == '\0') return 1;

  const char *runtime = getenv("XDG_RUNTIME_DIR");
  if (!runtime || runtime[0] == '\0') runtime = "/tmp";

  struct sockaddr_un addr;
  memset(&addr, 0, sizeof(addr));
  addr.sun_family = AF_UNIX;
  int n = snprintf(addr.sun_path, sizeof(addr.sun_path), "%s/qs-ipc.sock", runtime);
  if (n <= 0 || (size_t)n >= sizeof(addr.sun_path)) return 1;

  int fd = socket(AF_UNIX, SOCK_STREAM, 0);
  if (fd < 0) return 1;

  if (connect(fd, (struct sockaddr *)&addr, sizeof(addr)) < 0) {
    close(fd);
    return 1;
  }

  size_t len = strlen(argv[1]);
  char buf[256];
  if (len + 1 >= sizeof(buf)) {
    close(fd);
    return 1;
  }
  memcpy(buf, argv[1], len);
  buf[len] = '\n';

  ssize_t total = 0;
  ssize_t want = (ssize_t)(len + 1);
  while (total < want) {
    ssize_t w = write(fd, buf + total, (size_t)(want - total));
    if (w <= 0) {
      close(fd);
      return 1;
    }
    total += w;
  }

  close(fd);
  return 0;
}
