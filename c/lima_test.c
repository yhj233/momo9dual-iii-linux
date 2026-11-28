#include <stdio.h>
#include <fcntl.h>
#include <unistd.h>
#include <stdint.h>
#include <string.h>

typedef void* EGLDisplay; typedef void* EGLConfig; typedef void* EGLSurface; typedef void* EGLContext;
typedef unsigned int EGLBoolean; typedef int EGLint;
typedef void* (*FPROC)(const char*);
#define EGL_PLATFORM_GBM_KHR 0x31D7
#define EGL_NO_CONTEXT ((EGLContext)0)
#define EGL_NO_SURFACE ((EGLSurface)0)
#define EGL_OPENGL_ES2_BIT 0x0004
#define EGL_RENDERABLE_TYPE 0x3040
#define EGL_SURFACE_TYPE 0x3033
#define EGL_PBUFFER_BIT 0x0001
#define EGL_RED_SIZE 0x3024
#define EGL_GREEN_SIZE 0x3023
#define EGL_BLUE_SIZE 0x3022
#define EGL_ALPHA_SIZE 0x3021
#define EGL_NONE 0x3038
#define EGL_CONTEXT_CLIENT_VERSION 0x3098
#define EGL_WIDTH 0x3057
#define EGL_HEIGHT 0x3056
#define GL_VENDOR 0x1F00
#define GL_RENDERER 0x1F01
#define GL_VERSION 0x1F02

extern void* dlopen(const char*, int);
extern void* dlsym(void*, const char*);
extern char* dlerror(void);

typedef EGLDisplay (*FN_GETPLAT)(unsigned int, void*, const int*);
typedef EGLBoolean (*FN_INIT)(EGLDisplay, EGLint*, EGLint*);
typedef EGLBoolean (*FN_CHOOSE)(EGLDisplay, const EGLint*, EGLConfig*, EGLint, EGLint*);
typedef EGLSurface (*FN_PB)(EGLDisplay, EGLConfig, const EGLint*);
typedef EGLContext (*FN_CTX)(EGLDisplay, EGLConfig, EGLContext, const EGLint*);
typedef EGLBoolean (*FN_MAKE)(EGLDisplay, EGLSurface, EGLSurface, EGLContext);
typedef const char* (*FN_QUERY)(EGLDisplay, EGLint);
typedef const unsigned char* (*FN_GLGET)(unsigned int);
typedef void (*FN_GLCLEAR)(unsigned int);
typedef void (*FN_GLFINISH)(void);
typedef void* (*FN_GBMCREATE)(int);

int main(void) {
    void *egl = dlopen("libEGL.so.1", 2);
    void *gles = dlopen("libGLESv2.so.2", 2);
    void *gbm = dlopen("libgbm.so.1", 2);
    if (!egl || !gles || !gbm) { printf("DLOPEN FAIL egl=%p gles=%p gbm=%p\n", egl, gles, gbm); return 1; }
    FPROC getproc = (FPROC)dlsym(egl, "eglGetProcAddress");
    if (!getproc) { printf("NO eglGetProcAddress\n"); return 2; }

    FN_GBMCREATE gbm_create = (FN_GBMCREATE)dlsym(gbm, "gbm_create_device");
    if (!gbm_create) { printf("NO gbm_create_device\n"); return 3; }
    int fd = open("/dev/dri/renderD128", O_RDWR);
    if (fd < 0) { printf("NO renderD128\n"); return 4; }
    printf("renderD128 fd=%d\n", fd);
    void *dev = gbm_create(fd);
    if (!dev) { printf("gbm_create_device FAILED\n"); return 5; }
    printf("gbm device OK\n");

    FN_GETPLAT getplat = (FN_GETPLAT)getproc("eglGetPlatformDisplayEXT");
    FN_INIT initialize = (FN_INIT)getproc("eglInitialize");
    FN_CHOOSE choose = (FN_CHOOSE)getproc("eglChooseConfig");
    FN_PB pbuffer = (FN_PB)getproc("eglCreatePbufferSurface");
    FN_CTX createctx = (FN_CTX)getproc("eglCreateContext");
    FN_MAKE makecur = (FN_MAKE)getproc("eglMakeCurrent");
    FN_QUERY query = (FN_QUERY)getproc("eglQueryString");
    if (!getplat||!initialize||!choose||!pbuffer||!createctx||!makecur||!query) {
        printf("EGL PROC MISSING gp=%p init=%p choose=%p\n", getplat, initialize, choose); return 6;
    }
    EGLDisplay dpy = getplat(EGL_PLATFORM_GBM_KHR, dev, 0);
    if (!dpy) { printf("eglGetPlatformDisplay FAILED\n"); return 7; }
    EGLint major, minor;
    if (!initialize(dpy, &major, &minor)) { printf("eglInitialize FAILED\n"); return 8; }
    printf("EGL %d.%d  VENDOR=%s\n", major, minor, query(dpy, 0x3053));
    EGLConfig cfg; EGLint n=0;
    EGLint cfgattr[] = { EGL_SURFACE_TYPE, EGL_PBUFFER_BIT, EGL_RENDERABLE_TYPE, EGL_OPENGL_ES2_BIT,
                         EGL_RED_SIZE,8, EGL_GREEN_SIZE,8, EGL_BLUE_SIZE,8, EGL_ALPHA_SIZE,8, EGL_NONE };
    if (!choose(dpy, cfgattr, &cfg, 1, &n) || n<1) {
        printf("strict config n=%d, trying loose\n", n);
        EGLint loose[] = { EGL_RENDERABLE_TYPE, EGL_OPENGL_ES2_BIT, EGL_NONE };
        n=0; choose(dpy, loose, &cfg, 1, &n);
    }
    if (n<1) { printf("chooseConfig FAILED n=%d\n", n); return 9; }
    printf("config OK n=%d\n", n);
    EGLint pbattr[] = { EGL_WIDTH, 64, EGL_HEIGHT, 64, EGL_NONE };
    EGLSurface surf = pbuffer(dpy, cfg, pbattr);
    printf("pbuffer=%p (surfaceless fallback)\n", surf);
    EGLint cattr[] = { EGL_CONTEXT_CLIENT_VERSION, 2, EGL_NONE };
    EGLContext ctx = createctx(dpy, cfg, EGL_NO_CONTEXT, cattr);
    if (ctx == EGL_NO_CONTEXT) { printf("createContext FAILED\n"); return 11; }
    printf("context created\n");
    EGLSurface useSurf = (surf != EGL_NO_SURFACE) ? surf : EGL_NO_SURFACE;
    if (!makecur(dpy, useSurf, useSurf, ctx)) { printf("makeCurrent FAILED\n"); return 12; }
    printf("context current OK\n");
    FN_GLGET glget = (FN_GLGET)dlsym(gles, "glGetString");
    FN_GLCLEAR glclear = (FN_GLCLEAR)dlsym(gles, "glClear");
    FN_GLFINISH glfinish = (FN_GLFINISH)dlsym(gles, "glFinish");
    if (glget) {
        printf("GL_VENDOR=%s\n", glget(GL_VENDOR));
        printf("GL_RENDERER=%s\n", glget(GL_RENDERER));
        printf("GL_VERSION=%s\n", glget(GL_VERSION));
    } else printf("NO glGetString\n");
    if (glclear && glfinish) { glclear(0x4000); glfinish(); printf("draw OK\n"); }
    printf("LIMA_TEST_OK\n");
    return 0;
}
