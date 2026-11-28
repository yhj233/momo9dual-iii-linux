#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <fcntl.h>
#include <sys/mman.h>
#include <wayland-client.h>
#include <xkbcommon/xkbcommon.h>
#include "vk.h"
static struct wl_display*dpy;static struct wl_seat*seat;
static struct zwp_virtual_keyboard_manager_v1*mgr;static struct zwp_virtual_keyboard_v1*vk;
static struct xkb_keymap*km;
static void glob(void*d,struct wl_registry*r,uint32_t id,const char*n,uint32_t v){
 if(!strcmp(n,"wl_seat"))seat=wl_registry_bind(r,id,&wl_seat_interface,v>8?8:v);
 if(!strcmp(n,"zwp_virtual_keyboard_manager_v1"))mgr=wl_registry_bind(r,id,&zwp_virtual_keyboard_manager_v1_interface,1);}
static void erase(void*d,struct wl_registry*r,uint32_t id){}
static const struct wl_registry_listener rl={glob,erase};
static void key(uint32_t c,int dn){zwp_virtual_keyboard_v1_key(vk,0,c,dn);wl_display_roundtrip(dpy);}
int main(int argc,char**argv){
 dpy=wl_display_connect(NULL);if(!dpy)return 1;
 struct wl_registry*reg=wl_display_get_registry(dpy);wl_registry_add_listener(reg,&rl,NULL);
 wl_display_roundtrip(dpy);wl_display_roundtrip(dpy);
 if(!mgr||!seat)return 2;
 struct xkb_context*ctx=xkb_context_new(0);km=xkb_keymap_new_from_names(ctx,NULL,0);
 char*buf=xkb_keymap_get_as_string(km,XKB_KEYMAP_FORMAT_TEXT_V1);size_t len=strlen(buf)+1;
 int fd=memfd_create("km",0);write(fd,buf,len);lseek(fd,0,SEEK_SET);
 vk=zwp_virtual_keyboard_manager_v1_create_virtual_keyboard(mgr,seat);
 zwp_virtual_keyboard_v1_keymap(vk,1,fd,len);close(fd);wl_display_roundtrip(dpy);
 /* argv[1] = keysym name e.g. a, Return, BackSpace */
 if(argc>1){
  uint32_t kc=atoi(argv[1]);
  fprintf(stderr,"keycode %u\n",kc);
  if(kc){key(kc,1);key(kc,0);}
 }
 return 0;
}
