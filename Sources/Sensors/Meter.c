#include "Meter.h"
#include <IOKit/IOKitLib.h>
#include <stdint.h>
#include <math.h>
#include <string.h>
typedef struct {
    uint32_t key;
    uint8_t version[6];
    uint16_t revision, length;
    uint32_t cpu, gpu, memory;
    struct { uint32_t size, type; uint8_t attr; } info;
    uint8_t result, status, op;
    uint32_t index;
    uint8_t bytes[32];
} Query;
_Static_assert(sizeof(Query) == 80, "SMC request size");
static double reading(io_connect_t port, uint32_t key) {
    Query q = {.key = key, .op = 9}, reply = {0};
    size_t n = sizeof(reply);
    if (IOConnectCallStructMethod(port,2,&q,sizeof q,&reply,&n) || reply.result || n != sizeof reply) return NAN;
    q.info = reply.info;
    if (q.info.size != 4 && q.info.size != 2) return NAN;
    q.op = 5;
    if (IOConnectCallStructMethod(port,2,&q,sizeof q,&reply,&n) || reply.result || n != sizeof reply) return NAN;
    if (q.info.type == 'flt ' && q.info.size == 4) {
        float value;
        memcpy(&value,reply.bytes,4);
        return value;
    }
    if (q.info.size == 2 && (q.info.type == 'si16' || q.info.type == 'ui16')) {
        uint16_t value;
        memcpy(&value,reply.bytes,2);
        return q.info.type == 'si16' ? (int16_t)value : value;
    }
    return NAN;
}
Meter readMeters(void) {
    Meter m = {NAN,NAN,NAN,NAN};
    io_service_t s = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSMC"));
    if (!s) return m;
    io_connect_t port = 0;
    kern_return_t result = IOServiceOpen(s,mach_task_self(),0,&port);
    IOObjectRelease(s);
    if (result != KERN_SUCCESS) return m;
    m.input = reading(port,'PDTR');
    m.system = reading(port,'PSTR');
    m.volts = reading(port,'B0AV')/1000;
    m.amps = reading(port,'B0AC')/1000;
    IOServiceClose(port);
    return m;
}
