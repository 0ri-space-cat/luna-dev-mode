#define _GNU_SOURCE
#include <sys/socket.h>
#include <netinet/in.h>
#include <dlfcn.h>
#include <string.h>
int bind(int fd, const struct sockaddr *addr, socklen_t len) {
 int (*realbind)(int,const struct sockaddr*,socklen_t)=dlsym(RTLD_NEXT,"bind");
 if (addr && addr->sa_family==AF_INET && len>=sizeof(struct sockaddr_in)) {
   struct sockaddr_in local; memcpy(&local,addr,sizeof(local));local.sin_addr.s_addr=htonl(INADDR_LOOPBACK);
   return realbind(fd,(struct sockaddr*)&local,sizeof(local));
 }
 if (addr && addr->sa_family==AF_INET6 && len>=sizeof(struct sockaddr_in6)) {
   struct sockaddr_in6 local; memcpy(&local,addr,sizeof(local));local.sin6_addr=in6addr_loopback;
   return realbind(fd,(struct sockaddr*)&local,sizeof(local));
 }
 return realbind(fd,addr,len);
}
