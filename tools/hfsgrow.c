/* hfsgrow MOUNTPOINT BYTES: extend a mounted HFS+ volume in place (HFSIOC_RESIZE_VOLUME), host macOS.
 * Grow a root: cp -c work1.raw big.raw; truncate -s 100G big.raw; hdiutil attach -noverify -nobrowse
 *   -imagekey diskimage-class=CRawDiskImage -mountpoint M big.raw; cc -o hfsgrow tools/hfsgrow.c;
 *   ./hfsgrow M $((100*2**30 - 64*2**20)); hdiutil detach M. Used for 0188g (TEST_LOG). */
#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
#include <sys/ioctl.h>
extern int fsctl(const char *, unsigned long, void *, unsigned int);
#include <errno.h>
#include <string.h>
#define HFSIOC_RESIZE_VOLUME _IOW('h', 2, uint64_t)  /* apple-oss-distributions/hfs core/hfs_fsctl.h:256 */
int main(int c, char **v) {
	if (c != 3) { fprintf(stderr, "usage: hfsgrow MOUNT BYTES\n"); return 2; }
	uint64_t n = strtoull(v[2], 0, 0);
	if (fsctl(v[1], HFSIOC_RESIZE_VOLUME, &n, 0) != 0) { fprintf(stderr, "fsctl: %s\n", strerror(errno)); return 1; }
	printf("resized to %llu\n", (unsigned long long)n); return 0;
}
