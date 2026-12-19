/* 시험용: 게임이 보는 시계만 앞으로 밀기 (tools/econ_play.gd 가 써요). 환경 변수 CLOCK_SHIFT = 더할 초.
   gcc -shared -fPIC -O2 -o /tmp/clock_shift.so tools/clock_shift.c -ldl */
#define _GNU_SOURCE
#include <dlfcn.h>
#include <stdlib.h>
#include <sys/time.h>
#include <time.h>
static long long sh(void) { const char *e = getenv("CLOCK_SHIFT"); return e ? atoll(e) : 0; }
int gettimeofday(struct timeval *tv, void *tz) {
	static int (*f)(struct timeval *, void *);
	if (!f) f = dlsym(RTLD_NEXT, "gettimeofday");
	int r = f(tv, tz);
	if (tv) tv->tv_sec += sh();
	return r;
}
time_t time(time_t *t) {
	struct timeval tv;
	gettimeofday(&tv, 0);
	if (t) *t = tv.tv_sec;
	return tv.tv_sec;
}
int clock_gettime(clockid_t c, struct timespec *ts) {
	static int (*f)(clockid_t, struct timespec *);
	if (!f) f = dlsym(RTLD_NEXT, "clock_gettime");
	int r = f(c, ts);
	if (c == CLOCK_REALTIME && ts) ts->tv_sec += sh();
	return r;
}
