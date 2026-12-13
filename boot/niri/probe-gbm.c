#include <stdio.h>
#include <fcntl.h>
#include <unistd.h>
#include <gbm.h>
#include <EGL/egl.h>
int main(void) {
 int fd=open("/dev/dri/card0",O_RDWR|O_CLOEXEC);
 if(fd<0){perror("card");return 1;}
 struct gbm_device *g=gbm_create_device(fd);
 if(!g){perror("gbm");return 2;}
 EGLDisplay d=eglGetPlatformDisplay(0x31D7,g,NULL);
 EGLint a=0,b=0;
 int ok=eglInitialize(d,&a,&b);
 printf("GBM %s EGL %d.%d status %d err %#x\n",gbm_device_get_backend_name(g),a,b,ok,eglGetError());
 for(int i=0;i<2;i++){
 struct gbm_bo *bo=gbm_bo_create(g,1200,1920,GBM_FORMAT_XRGB8888,GBM_BO_USE_SCANOUT|(i?GBM_BO_USE_LINEAR:GBM_BO_USE_RENDERING));
 if(!bo){perror("alloc");continue;}
 int dma=gbm_bo_get_fd(bo);
 printf("scanout + %s stride %d DMA-BUF fd %d\n",i?"linear":"rendering",gbm_bo_get_stride(bo),dma);
 if(dma>=0)close(dma);
 gbm_bo_destroy(bo);
 }
 if(ok)eglTerminate(d);
 gbm_device_destroy(g);close(fd);
}
