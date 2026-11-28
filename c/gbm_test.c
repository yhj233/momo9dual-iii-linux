#include <stdio.h>
#include <string.h>
#include <stdlib.h>
#include <fcntl.h>
#include <unistd.h>
#include <stdint.h>
extern void* dlopen(const char*, int);
extern void* dlsym(void*, const char*);
extern char* dlerror(void);

typedef void* EGLDisplay; typedef void* EGLConfig; typedef void* EGLSurface; typedef void* EGLContext;
typedef unsigned int EGLBoolean; typedef int EGLint;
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
#define EGL_VENDOR 0x3053
#define EGL_RENDERER 0x305B
#define EGL_VERSION 0x3054
#define GL_VENDOR 0x1F00
#define GL_RENDERER 0x1F01
#define GL_VERSION 0x1F02

static void* (*eglGetProcAddress_ptr)(const char*);
typedef EGLDisplay (*fn_getdisplay)(unsigned int*);
typedef EGLBoolean (*fn_init)(EGLDisplay, EGLint*, EGLint*);
typedef EGLBoolean (*fn_choose)(EGLDisplay, const EGLint*, EGLConfig*, EGLint, EGLint*);
typedef EGLSurface (*fn_pbuffer)(EGLDisplay, EGLConfig, const EGLint*);
typedef EGLContext (*fn_ctx)(EGLDisplay, EGLConfig, EGLContext, const EGLint*);
typedef EGLBoolean (*fn_make)(EGLDisplay, EGLSurface, EGLSurface, EGLContext);
typedef const char* (*fn_query)(EGLDisplay, EGLint);
typedef unsigned char* (*fn_gles_get)(unsigned int);
typedef void (*fn_gles_clear)(float,float,float,float);
typedef void (*fn_gles_finish)(void);

int main(void) {
    void *lib = dlopen("libEGL.so.1", 2);
    if (!lib) { printf("NO libEGL: %s\n", dlerror()); return 1; }
    fn_getdisplay getdisp = (fn_getdisplay)dlsym(lib, "eglGetDisplay");
    fn_init initialize = (fn_init)dlsym(lib, "eglInitialize");
    fn_choose choose = (fn_choose)dlsym(lib, "eglChooseConfig");
    fn_pbuffer pbuffer = (fn_pbuffer)dlsym(lib, "eglCreatePbufferSurface");
    fn_ctx createctx = (fn_ctx)dlsym(lib, "eglCreateContext");
    fn_make makecur = (fn_make)dlsym(lib, "eglMakeCurrent");
    fn_query query = (fn_query)dlsym(lib, "eglQueryString");
    if (!getdisp||!initialize||!choose||!pbuffer||!createctx||!makecur||!query) { printf("EGL SYMBOL MISSING\n"); return 2; }

    int fd = open("/dev/dri/renderD128", O_RDWR);
    if (fd < 0) { printf("NO renderD128\n"); return 3; }
    printf("renderD128 opened fd=%d\n", fd);

    EGLDisplay dpy = getdisp((unsigned int*)(intptr_t)fd);
    EGLint major, minor;
    if (!initialize(dpy, &major, &minor)) { printf("eglInitialize FAILED\n"); return 4; }
    printf("EGL %d.%d initialized\n", major, minor);
    printf("EGL_VENDOR=%s\n", query(dpy, EGL_VENDOR));
    printf("EGL_VERSION=%s\n", query(dpy, EGL_VERSION));

    EGLint cfgattr[] = { EGL_SURFACE_TYPE, EGL_PBUFFER_BIT, EGL_RENDERABLE_TYPE, EGL_OPENGL_ES2_BIT,
                         EGL_RED_SIZE,8, EGL_GREEN_SIZE,8, EGL_BLUE_SIZE,8, EGL_ALPHA_SIZE,8, EGL_NONE };
    EGLConfig cfg; EGLint n;
    if (!choose(dpy, cfgattr, &cfg, 1, &n) || n<1) { printf("eglChooseConfig FAILED\n"); return 5; }
    EGLint pbattr[] = { EGL_WIDTH, 64, EGL_HEIGHT, 64, EGL_NONE };
    EGLSurface surf = pbuffer(dpy, cfg, pbattr);
    if (surf == EGL_NO_SURFACE) { printf("pbuffer FAILED\n"); return 6; }
    EGLint cattr[] = { EGL_CONTEXT_CLIENT_VERSION, 2, EGL_NONE };
    EGLContext ctx = createctx(dpy, cfg, EGL_NO_CONTEXT, cattr);
    if (ctx == EGL_NO_CONTEXT) { printf("createContext FAILED\n"); return 7; }
    if (!makecur(dpy, surf, surf, ctx)) { printf("makeCurrent FAILED\n"); return 8; }
    printf("context current OK\n");

    void *gles = dlopen("libGLESv2.so.2", 2);
    if (gles) {
        fn_gles_get glget = (fn_gles_get)dlsym(gles, "glGetString");
        fn_gles_clear glclear = (fn_gles_clear)dlsym(gles, "glClear");
        fn_gles_finish glfinish = (fn_gles_finish)dlsym(gles, "glFinish");
        if (glget) {
            printf("GL_VENDOR=%s\n", (char*)glget(GL_VENDOR));
            printf("GL_RENDERER=%s\n", (char*)glget(GL_RENDERER));
            printf("GL_VERSION=%s\n", (char*)glget(GL_VERSION));
        }
        if (glclear && glfinish) { glclear(0,0,0,1); glfinish(); printf("glClear+glFinish OK\n"); }
    } else { printf("NO libGLESv2\n"); }
    printf("LIMA_TEST_OK\n");
    return 0;
}
