#include "OGCoreSocket.h"
#include "OGCoreSOCKS.h"

#include <arpa/inet.h>
#include <errno.h>
#include <fcntl.h>
#include <ifaddrs.h>
#include <net/if.h>
#include <netdb.h>
#include <netinet/in.h>
#include <netinet/tcp.h>
#include <poll.h>
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>
#include <sys/socket.h>
#include <sys/time.h>
#include <time.h>
#include <unistd.h>

#define OG_ADDRESS_RECORD_SIZE 132
#define OG_ADDRESS_RECORD_CAPACITY 0x80
#define OG_CACHE_SIZE 64
#define OG_ADDRESS_LIMIT 16

typedef struct {
    int used;
    char name[256];
    uint8_t addresses[OG_ADDRESS_LIMIT * OG_ADDRESS_RECORD_SIZE];
    int count;
    double resolvedAt;
    int preferredFamily;
    uint8_t lastAddress[OG_ADDRESS_RECORD_SIZE];
    int resolving;
    uint64_t token;
    int resolveDone;
    int resolveError;
    int tempCount;
    uint8_t tempAddresses[OG_ADDRESS_LIMIT * OG_ADDRESS_RECORD_SIZE];
} OGCoreDnsEntry;

typedef struct {
    int used;
    uint8_t address[OG_ADDRESS_RECORD_SIZE];
    int count;
    double retryAt;
} OGCoreLatencyEntry;

typedef struct {
    int index;
    uint64_t token;
    char host[256];
    int count;
    int error;
    uint8_t addresses[OG_ADDRESS_LIMIT * OG_ADDRESS_RECORD_SIZE];
} OGCoreResolution;

static pthread_mutex_t gSocketLock = PTHREAD_MUTEX_INITIALIZER;
static pthread_cond_t gSocketCondition = PTHREAD_COND_INITIALIZER;
static OGCoreDnsEntry gDnsCache[OG_CACHE_SIZE];
static OGCoreLatencyEntry gLatencyCache[OG_CACHE_SIZE];
static int gNetworkInitialized;
static uint64_t gNetworkHash;
static int gNetworkGeneration;
static double gNetworkLastCheck;
static uint64_t gResolutionSequence;
static void *gLogSink;

static double socketNow(void)
{
    struct timeval timeValue;
    gettimeofday(&timeValue, NULL);
    return (double)timeValue.tv_sec + (double)timeValue.tv_usec / 1000000.0;
}

const char *OGCoreSocketRevision(void)
{
    return "socket-lease-2";
}

int OGCoreSocketPrepare(int fd)
{
#if defined(SO_NOSIGPIPE)
    int one = 1;
    return setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &one, sizeof(one));
#elif defined(MSG_NOSIGNAL)
    return fcntl(fd, F_GETFD) < 0 ? -1 : 0;
#else
#error Socket writes require SO_NOSIGPIPE or MSG_NOSIGNAL
#endif
}

int OGCoreSocketDuplicate(int fd)
{
    int duplicate;
    do {
        duplicate = dup(fd);
    } while (duplicate < 0 && errno == EINTR);
    if (duplicate < 0) return -1;
    if (fcntl(duplicate, F_SETFD, FD_CLOEXEC) < 0 || OGCoreSocketPrepare(duplicate) < 0) {
        int failure = errno;
        close(duplicate);
        errno = failure;
        return -1;
    }
    return duplicate;
}

ssize_t OGCoreSocketSend(int fd, const void *bytes, size_t size)
{
#if defined(MSG_NOSIGNAL)
    return send(fd, bytes, size, MSG_NOSIGNAL);
#else
    if (OGCoreSocketPrepare(fd) < 0) return -1;
    return send(fd, bytes, size, 0);
#endif
}

static int addressFamily(const uint8_t *record)
{
    return record[1];
}

static int addressLength(const uint8_t *record)
{
    int length;
    memcpy(&length, record + OG_ADDRESS_RECORD_CAPACITY, sizeof(length));
    return length;
}

static void setAddressPort(uint8_t *record, uint16_t port)
{
    record[2] = (uint8_t)(port >> 8);
    record[3] = (uint8_t)port;
}

static uint64_t interfaceHash(void)
{
    struct ifaddrs *interfaces = NULL;
    if (getifaddrs(&interfaces) != 0) return 0;
    uint64_t hash = 1469598103934665603ULL;
    for (struct ifaddrs *item = interfaces; item != NULL; item = item->ifa_next) {
        if (!item->ifa_addr || !item->ifa_name) continue;
        if ((item->ifa_flags & IFF_UP) == 0) continue;
        if ((item->ifa_flags & IFF_LOOPBACK) != 0) continue;
        int family = item->ifa_addr->sa_family;
        if (family != AF_INET && family != AF_INET6) continue;
        size_t nameLength = strlen(item->ifa_name);
        for (size_t i = 0; i < nameLength; i++) {
            hash ^= (uint8_t)item->ifa_name[i];
            hash *= 1099511628211ULL;
        }
        hash ^= (uint8_t)family;
        hash *= 1099511628211ULL;
        size_t bytes = family == AF_INET ? 4 : 16;
        const uint8_t *address = family == AF_INET
            ? (const uint8_t *)&((struct sockaddr_in *)item->ifa_addr)->sin_addr
            : (const uint8_t *)&((struct sockaddr_in6 *)item->ifa_addr)->sin6_addr;
        for (size_t i = 0; i < bytes; i++) {
            hash ^= address[i];
            hash *= 1099511628211ULL;
        }
    }
    freeifaddrs(interfaces);
    return hash;
}

static void networkUpdateLocked(void)
{
    double now = socketNow();
    if (gNetworkInitialized && now - gNetworkLastCheck < 1.0) return;
    gNetworkLastCheck = now;
    uint64_t hash = interfaceHash();
    if (gNetworkInitialized && hash != gNetworkHash) {
        gNetworkGeneration++;
        memset(gLatencyCache, 0, sizeof(gLatencyCache));
        for (int i = 0; i < OG_CACHE_SIZE; i++) {
            OGCoreDnsEntry *entry = &gDnsCache[i];
            if (!entry->used) continue;
            entry->preferredFamily = 0;
            memset(entry->lastAddress, 0, sizeof(entry->lastAddress));
            if (entry->resolvedAt > now - 30.0) entry->resolvedAt = now - 30.0;
        }
    }
    gNetworkHash = hash;
    gNetworkInitialized = 1;
}

static OGCoreDnsEntry *findOrCreateEntryLocked(const char *host, int *created)
{
    int freeIndex = -1;
    int oldestIndex = -1;
    double oldestTime = 0;
    for (int i = 0; i < OG_CACHE_SIZE; i++) {
        OGCoreDnsEntry *entry = &gDnsCache[i];
        if (entry->used && strcasecmp(entry->name, host) == 0) {
            if (created) *created = 0;
            return entry;
        }
        if (!entry->used) {
            if (freeIndex < 0) freeIndex = i;
        } else if (!entry->resolving) {
            if (oldestIndex < 0 || entry->resolvedAt < oldestTime) {
                oldestIndex = i;
                oldestTime = entry->resolvedAt;
            }
        }
    }
    int index = freeIndex >= 0 ? freeIndex : oldestIndex;
    if (index < 0) index = 0;
    OGCoreDnsEntry *entry = &gDnsCache[index];
    memset(entry, 0, sizeof(*entry));
    entry->used = 1;
    snprintf(entry->name, sizeof(entry->name), "%s", host);
    if (created) *created = 1;
    return entry;
}

static OGCoreDnsEntry *findEntryLocked(const char *host)
{
    for (int i = 0; i < OG_CACHE_SIZE; i++) {
        OGCoreDnsEntry *entry = &gDnsCache[i];
        if (entry->used && strcasecmp(entry->name, host) == 0) return entry;
    }
    return NULL;
}

static double latencyPenaltyLocked(const uint8_t *record, double now)
{
    for (int i = 0; i < OG_CACHE_SIZE; i++) {
        OGCoreLatencyEntry *entry = &gLatencyCache[i];
        if (!entry->used) continue;
        if (memcmp(entry->address, record, OG_ADDRESS_RECORD_SIZE) == 0) {
            return entry->retryAt > now ? entry->retryAt : 0.0;
        }
    }
    return 0.0;
}

static void latencyRecordLocked(const uint8_t *record, double now)
{
    OGCoreLatencyEntry *selected = NULL;
    int oldestIndex = -1;
    double oldestTime = 0;
    for (int i = 0; i < OG_CACHE_SIZE; i++) {
        OGCoreLatencyEntry *entry = &gLatencyCache[i];
        if (entry->used && memcmp(entry->address, record, OG_ADDRESS_RECORD_SIZE) == 0) {
            selected = entry;
            break;
        }
        if (!entry->used) {
            if (oldestIndex < 0) oldestIndex = i;
        } else if (oldestIndex < 0 || entry->retryAt < oldestTime) {
            if (!entry->used || entry->retryAt < oldestTime) {
                if (!entry->used) continue;
                oldestIndex = i;
                oldestTime = entry->retryAt;
            }
        }
    }
    if (!selected) {
        if (oldestIndex < 0) oldestIndex = 0;
        selected = &gLatencyCache[oldestIndex];
        memset(selected, 0, sizeof(*selected));
        selected->used = 1;
        memcpy(selected->address, record, OG_ADDRESS_RECORD_SIZE);
    }
    int previous = selected->count;
    selected->count = previous + 1;
    double delay;
    if (previous < 1) {
        delay = 1.0;
    } else {
        int exponent = previous + 1;
        if (exponent > 6) exponent = 6;
        delay = (double)(1 << exponent);
        if (delay > 60.0) delay = 60.0;
    }
    selected->retryAt = now + delay;
}

static void latencyClearLocked(const uint8_t *record)
{
    for (int i = 0; i < OG_CACHE_SIZE; i++) {
        OGCoreLatencyEntry *entry = &gLatencyCache[i];
        if (entry->used && memcmp(entry->address, record, OG_ADDRESS_RECORD_SIZE) == 0) {
            memset(entry, 0, sizeof(*entry));
            break;
        }
    }
}

static void recordLatency(const uint8_t *record)
{
    pthread_mutex_lock(&gSocketLock);
    latencyRecordLocked(record, socketNow());
    pthread_mutex_unlock(&gSocketLock);
}

static int sameAddress(const uint8_t *first, const uint8_t *second)
{
    int family = addressFamily(first);
    if (family != addressFamily(second)) return 0;
    if (family == AF_INET) return memcmp(first + 4, second + 4, 4) == 0;
    if (family == AF_INET6) return memcmp(first + 8, second + 8, 16) == 0;
    return 0;
}

static void *dnsResolutionThread(void *argument)
{
    OGCoreResolution *resolution = (OGCoreResolution *)argument;
    struct addrinfo hints;
    memset(&hints, 0, sizeof(hints));
    hints.ai_family = AF_UNSPEC;
    hints.ai_socktype = SOCK_STREAM;
    hints.ai_protocol = IPPROTO_TCP;
    struct addrinfo *result = NULL;
    int status = getaddrinfo(resolution->host, NULL, &hints, &result);
    int count = 0;
    if (status == 0) {
        for (struct addrinfo *item = result; item && count < OG_ADDRESS_LIMIT; item = item->ai_next) {
            if (item->ai_family != AF_INET && item->ai_family != AF_INET6) continue;
            if (!item->ai_addr || item->ai_addrlen == 0 ||
                item->ai_addrlen > OG_ADDRESS_RECORD_CAPACITY) continue;
            int duplicate = 0;
            for (int i = 0; i < count; i++) {
                uint8_t *existing = resolution->addresses + i * OG_ADDRESS_RECORD_SIZE;
                if (addressLength(existing) == (int)item->ai_addrlen &&
                    addressFamily(existing) == item->ai_family &&
                    memcmp(existing, item->ai_addr, item->ai_addrlen) == 0) {
                    duplicate = 1;
                    break;
                }
            }
            if (duplicate) continue;
            uint8_t *record = resolution->addresses + count * OG_ADDRESS_RECORD_SIZE;
            memset(record, 0, OG_ADDRESS_RECORD_SIZE);
            memcpy(record, item->ai_addr, item->ai_addrlen);
            int length = (int)item->ai_addrlen;
            memcpy(record + OG_ADDRESS_RECORD_CAPACITY, &length, sizeof(length));
            count++;
        }
    }
    if (result) freeaddrinfo(result);
    if (status == 0 && count == 0) status = 8;
    resolution->count = count;
    resolution->error = status;

    pthread_mutex_lock(&gSocketLock);
    OGCoreDnsEntry *entry = &gDnsCache[resolution->index];
    if (entry->token == resolution->token) {
        entry->tempCount = count;
        entry->resolveError = status;
        if (count > 0) {
            memcpy(entry->addresses, resolution->addresses,
                   (size_t)count * OG_ADDRESS_RECORD_SIZE);
            entry->count = count;
            entry->resolvedAt = socketNow();
        }
        entry->resolving = 0;
        entry->resolveDone = 1;
        pthread_cond_broadcast(&gSocketCondition);
    }
    pthread_mutex_unlock(&gSocketLock);
    free(resolution);
    return NULL;
}

static int resolutionFailureCode(int error)
{
    if (error == 7 || error == 8) return 1;
    if (error == 2) return 7;
    return 2;
}

static int copyCachedAddressesLocked(OGCoreDnsEntry *entry, uint16_t port,
                                     void *addresses, int maximum)
{
    int count = entry->count;
    if (count > maximum) count = maximum;
    if (count < 1) return 0;
    memcpy(addresses, entry->addresses, (size_t)count * OG_ADDRESS_RECORD_SIZE);
    for (int i = 0; i < count; i++) {
        setAddressPort((uint8_t *)addresses + i * OG_ADDRESS_RECORD_SIZE, port);
    }
    return count;
}

int OGCoreSocketResolve(const char *host, uint16_t port, double timeout,
                        void *addresses, int maximum, int *status)
{
    if (status) *status = 0;
    if (!host || !host[0] || strlen(host) > 255 || maximum <= 0 || !addresses) {
        if (status) *status = 1;
        return 0;
    }
    char literal[256];
    const char *lookup = host;
    size_t hostLength = strlen(host);
    if (hostLength >= 3 && host[0] == '[' && host[hostLength - 1] == ']' &&
        hostLength - 2 <= 63) {
        memcpy(literal, host + 1, hostLength - 2);
        literal[hostLength - 2] = 0;
        lookup = literal;
    }
    uint8_t *first = (uint8_t *)addresses;
    memset(first, 0, OG_ADDRESS_RECORD_SIZE);
    if (inet_pton(AF_INET, lookup, first + 4) == 1) {
        first[1] = AF_INET;
        setAddressPort(first, port);
        int length = 16;
        memcpy(first + OG_ADDRESS_RECORD_CAPACITY, &length, sizeof(length));
        return 1;
    }
    memset(first, 0, OG_ADDRESS_RECORD_SIZE);
    if (inet_pton(AF_INET6, lookup, first + 8) == 1) {
        first[1] = AF_INET6;
        setAddressPort(first, port);
        int length = 28;
        memcpy(first + OG_ADDRESS_RECORD_CAPACITY, &length, sizeof(length));
        return 1;
    }
    if (!(timeout > 0.0)) timeout = 5.0;
    double start = socketNow();
    double deadline = start + timeout;
    pthread_mutex_lock(&gSocketLock);
    networkUpdateLocked();
    int created = 0;
    OGCoreDnsEntry *entry = findOrCreateEntryLocked(host, &created);
    double now = socketNow();
    if (entry->count > 0 && now - entry->resolvedAt < 30.0) {
        int count = copyCachedAddressesLocked(entry, port, addresses, maximum);
        pthread_mutex_unlock(&gSocketLock);
        return count;
    }
    if (!entry->resolving) {
        OGCoreResolution *resolution = (OGCoreResolution *)calloc(1, sizeof(*resolution));
        if (resolution) {
            int index = (int)(entry - gDnsCache);
            snprintf(resolution->host, sizeof(resolution->host), "%s", host);
            resolution->token = ++gResolutionSequence;
            resolution->index = index;
            entry->token = resolution->token;
            entry->resolveDone = 0;
            entry->resolveError = 0;
            entry->tempCount = 0;
            entry->resolving = 1;
            pthread_t thread;
            if (pthread_create(&thread, NULL, dnsResolutionThread, resolution) == 0) {
                pthread_detach(thread);
            } else {
                entry->resolving = 0;
                entry->resolveDone = 1;
                entry->resolveError = 2;
                free(resolution);
            }
        } else {
            entry->resolveError = 2;
            entry->resolveDone = 1;
        }
    }
    while (!entry->resolveDone) {
        now = socketNow();
        if (now >= deadline) break;
        struct timespec timeValue;
        timeValue.tv_sec = (time_t)deadline;
        timeValue.tv_nsec = (long)((deadline - (double)timeValue.tv_sec) * 1000000000.0);
        pthread_cond_timedwait(&gSocketCondition, &gSocketLock, &timeValue);
    }
    int resolved = entry->resolveDone;
    int resultCount = 0;
    int failure = 0;
    if (resolved && entry->tempCount > 0) {
        resultCount = entry->tempCount < maximum ? entry->tempCount : maximum;
        memcpy(addresses, entry->addresses,
               (size_t)resultCount * OG_ADDRESS_RECORD_SIZE);
        for (int i = 0; i < resultCount; i++) {
            setAddressPort((uint8_t *)addresses + i * OG_ADDRESS_RECORD_SIZE, port);
        }
    } else {
        double freshNow = socketNow();
        if (entry->count > 0 && freshNow - entry->resolvedAt < 600.0) {
            resultCount = copyCachedAddressesLocked(entry, port, addresses, maximum);
        } else {
            if (resolved) failure = entry->resolveError;
            else failure = 2;
            if (status) *status = resolutionFailureCode(failure);
        }
    }
    pthread_mutex_unlock(&gSocketLock);
    return resultCount;
}

int OGCoreSocketNetworkGeneration(void)
{
    pthread_mutex_lock(&gSocketLock);
    networkUpdateLocked();
    int generation = gNetworkGeneration;
    pthread_mutex_unlock(&gSocketLock);
    return generation;
}

int OGCoreSocketPreferredFamily(const char *host)
{
    if (!host || !host[0]) return 0;
    pthread_mutex_lock(&gSocketLock);
    OGCoreDnsEntry *entry = findEntryLocked(host);
    int family = entry ? entry->preferredFamily : 0;
    pthread_mutex_unlock(&gSocketLock);
    return family;
}

int OGCoreSocketRememberFamily(const char *host, int family)
{
    if (!host || !host[0] || strlen(host) > 255) return 0;
    if (family != AF_INET && family != AF_INET6) return 0;
    pthread_mutex_lock(&gSocketLock);
    int created = 0;
    OGCoreDnsEntry *entry = findOrCreateEntryLocked(host, &created);
    entry->preferredFamily = family;
    pthread_mutex_unlock(&gSocketLock);
    return 1;
}

int OGCoreSocketOrderAddresses(void *addresses, int count, int family)
{
    if (!addresses || count < 2 || count > OG_ADDRESS_LIMIT) return 0;
    uint8_t *records = (uint8_t *)addresses;
    uint8_t temporary[OG_ADDRESS_LIMIT * OG_ADDRESS_RECORD_SIZE];
    int selected[OG_ADDRESS_LIMIT];
    memset(selected, 0, sizeof(selected));
    if (family == 0) family = AF_INET6;
    for (int i = 0; i < count; i++) {
        int chosen = -1;
        for (int j = 0; j < count; j++) {
            if (!selected[j] && addressFamily(records + j * OG_ADDRESS_RECORD_SIZE) == family) {
                chosen = j;
                break;
            }
        }
        if (chosen < 0) {
            for (int j = 0; j < count; j++) {
                if (!selected[j]) {
                    chosen = j;
                    break;
                }
            }
        }
        if (chosen < 0) chosen = 0;
        selected[chosen] = 1;
        memcpy(temporary + i * OG_ADDRESS_RECORD_SIZE,
               records + chosen * OG_ADDRESS_RECORD_SIZE, OG_ADDRESS_RECORD_SIZE);
        family = addressFamily(records + chosen * OG_ADDRESS_RECORD_SIZE) == AF_INET
            ? AF_INET6 : AF_INET;
    }
    memcpy(records, temporary, (size_t)count * OG_ADDRESS_RECORD_SIZE);
    return 0;
}

typedef struct {
    int fd;
    int originalFlags;
    int addressIndex;
    double started;
} OGCoreConnectAttempt;

static int connectErrorCategory(int error)
{
    switch (error) {
        case EADDRNOTAVAIL:
        case ENETDOWN:
        case ENETUNREACH:
        case EHOSTDOWN:
        case EHOSTUNREACH:
            return 4;
        case ENETRESET:
        case ECONNABORTED:
        case ENOBUFS:
        case EISCONN:
        case ENOTCONN:
        case ESHUTDOWN:
        case ETOOMANYREFS:
        case ELOOP:
        case ENAMETOOLONG:
            return 6;
        case ECONNRESET:
        case ECONNREFUSED:
            return 3;
        case ETIMEDOUT:
            return 5;
        default:
            return 1;
    }
}

static int connectErrorLevel(int category)
{
    if (category == 3) return 4;
    if (category == 4) return 3;
    if (category == 5) return 2;
    return 1;
}

static void recordConnectError(int error, int *failure, int *level)
{
    int category = connectErrorCategory(error);
    int errorLevel = connectErrorLevel(category);
    if (errorLevel > *level) {
        *level = errorLevel;
        *failure = category;
    }
}

int OGCoreSocketConnect(const char *host, uint16_t port, double timeout,
                        int *failure, int *elapsed)
{
    if (failure) *failure = 0;
    if (!(timeout > 0.0)) timeout = 5.0;
    double start = socketNow();
    double deadline = start + timeout;
    uint8_t addresses[OG_ADDRESS_LIMIT * OG_ADDRESS_RECORD_SIZE];
    int status = 0;
    int count = OGCoreSocketResolve(host, port, timeout, addresses,
                                    OG_ADDRESS_LIMIT, &status);
    if (count < 1) {
        if (failure) *failure = status ? status : 2;
        return -1;
    }
    uint8_t lastAddress[OG_ADDRESS_RECORD_SIZE];
    int hasLastAddress = 0;
    pthread_mutex_lock(&gSocketLock);
    OGCoreDnsEntry *lastEntry = findEntryLocked(host);
    if (lastEntry && addressFamily(lastEntry->lastAddress) != 0) {
        memcpy(lastAddress, lastEntry->lastAddress, sizeof(lastAddress));
        hasLastAddress = 1;
    }
    pthread_mutex_unlock(&gSocketLock);
    if (hasLastAddress) {
        for (int i = 1; i < count; i++) {
            if (sameAddress(addresses + i * OG_ADDRESS_RECORD_SIZE, lastAddress)) {
                uint8_t record[OG_ADDRESS_RECORD_SIZE];
                memcpy(record, addresses + i * OG_ADDRESS_RECORD_SIZE, sizeof(record));
                memmove(addresses + OG_ADDRESS_RECORD_SIZE, addresses,
                        (size_t)i * OG_ADDRESS_RECORD_SIZE);
                memcpy(addresses, record, sizeof(record));
                break;
            }
        }
    }
    int preferred = OGCoreSocketPreferredFamily(host);
    OGCoreSocketOrderAddresses(addresses, count, preferred);
    double now = socketNow();
    double penalties[OG_ADDRESS_LIMIT];
    for (int i = 0; i < count; i++) {
        pthread_mutex_lock(&gSocketLock);
        penalties[i] = latencyPenaltyLocked(addresses + i * OG_ADDRESS_RECORD_SIZE, now);
        pthread_mutex_unlock(&gSocketLock);
    }
    for (int i = 1; i < count; i++) {
        uint8_t record[OG_ADDRESS_RECORD_SIZE];
        memcpy(record, addresses + i * OG_ADDRESS_RECORD_SIZE, OG_ADDRESS_RECORD_SIZE);
        double penalty = penalties[i];
        int j = i;
        while (j > 0 && penalties[j - 1] > penalty) {
            memcpy(addresses + j * OG_ADDRESS_RECORD_SIZE,
                   addresses + (j - 1) * OG_ADDRESS_RECORD_SIZE, OG_ADDRESS_RECORD_SIZE);
            penalties[j] = penalties[j - 1];
            j--;
        }
        memcpy(addresses + j * OG_ADDRESS_RECORD_SIZE, record, OG_ADDRESS_RECORD_SIZE);
        penalties[j] = penalty;
    }
    OGCoreConnectAttempt attempts[OG_ADDRESS_LIMIT];
    int attemptCount = 0;
    int nextIndex = 0;
    double nextAttemptAt = start;
    int selectedFd = -1;
    int selectedIndex = -1;
    int selectedFlags = 0;
    double selectedStart = 0;
    int worstFailure = 5;
    int worstLevel = 0;

    while (socketNow() < deadline) {
        double current = socketNow();
        while (nextIndex < count && attemptCount < OG_ADDRESS_LIMIT &&
               (attemptCount == 0 || current >= nextAttemptAt)) {
            int index = nextIndex++;
            uint8_t *record = addresses + index * OG_ADDRESS_RECORD_SIZE;
            int family = addressFamily(record);
            int fd = socket(family, SOCK_STREAM, IPPROTO_TCP);
            double started = socketNow();
            if (fd < 0) {
                recordConnectError(errno, &worstFailure, &worstLevel);
                current = socketNow();
                continue;
            }
            if (fd >= 1024) {
                close(fd);
                recordConnectError(EMFILE, &worstFailure, &worstLevel);
                current = socketNow();
                continue;
            }
            int flags = fcntl(fd, F_GETFL, 0);
            if (flags < 0) {
                int error = errno;
                close(fd);
                recordConnectError(error, &worstFailure, &worstLevel);
                current = socketNow();
                continue;
            }
            int one = 1;
            OGCoreSocketPrepare(fd);
            setsockopt(fd, IPPROTO_TCP, TCP_NODELAY, &one, sizeof(one));
            fcntl(fd, F_SETFL, flags | O_NONBLOCK);
            int result = connect(fd, (const struct sockaddr *)record, addressLength(record));
            if (result == 0) {
                selectedFd = fd;
                selectedIndex = index;
                selectedFlags = flags;
                selectedStart = started;
                break;
            }
            int error = errno;
            if (error == EINPROGRESS || error == EINTR) {
                attempts[attemptCount].fd = fd;
                attempts[attemptCount].originalFlags = flags;
                attempts[attemptCount].addressIndex = index;
                attempts[attemptCount].started = started;
                attemptCount++;
                nextAttemptAt = socketNow() + 0.25;
                break;
            }
            close(fd);
            recordConnectError(error, &worstFailure, &worstLevel);
            recordLatency(record);
            current = socketNow();
        }
        if (selectedFd >= 0) break;
        if (attemptCount == 0 && nextIndex >= count) break;
        current = socketNow();
        double wake = deadline;
        if (nextIndex < count && nextAttemptAt < wake) wake = nextAttemptAt;
        int waitMilliseconds = (int)((wake - current) * 1000.0) + 1;
        if (waitMilliseconds < 0) waitMilliseconds = 0;
        struct pollfd descriptors[OG_ADDRESS_LIMIT];
        for (int i = 0; i < attemptCount; i++) {
            descriptors[i].fd = attempts[i].fd;
            descriptors[i].events = POLLOUT;
            descriptors[i].revents = 0;
        }
        int polled = poll(descriptors, (nfds_t)attemptCount, waitMilliseconds);
        if (polled < 0) {
            if (errno == EINTR) continue;
            break;
        }
        if (polled == 0) {
            if (socketNow() >= deadline) break;
            continue;
        }
        int index = 0;
        while (index < attemptCount) {
            if (descriptors[index].revents != 0) {
                int fd = attempts[index].fd;
                int error = 0;
                socklen_t errorLength = sizeof(error);
                if (getsockopt(fd, SOL_SOCKET, SO_ERROR, &error, &errorLength) != 0) {
                    error = errno;
                }
                if (error == 0) {
                    selectedFd = fd;
                    selectedIndex = attempts[index].addressIndex;
                    selectedFlags = attempts[index].originalFlags;
                    selectedStart = attempts[index].started;
                    for (int j = index + 1; j < attemptCount; j++) {
                        attempts[j - 1] = attempts[j];
                    }
                    attemptCount--;
                    break;
                }
                close(fd);
                recordConnectError(error, &worstFailure, &worstLevel);
                recordLatency(addresses + attempts[index].addressIndex * OG_ADDRESS_RECORD_SIZE);
                for (int j = index + 1; j < attemptCount; j++) {
                    attempts[j - 1] = attempts[j];
                }
                attemptCount--;
                nextAttemptAt = socketNow();
                break;
            }
            index++;
        }
        if (selectedFd >= 0) break;
    }
    for (int i = 0; i < attemptCount; i++) close(attempts[i].fd);
    if (selectedFd < 0) {
        if (failure) *failure = worstFailure;
        return -1;
    }
    if (fcntl(selectedFd, F_SETFL, selectedFlags) < 0) {
        close(selectedFd);
        if (failure) *failure = 6;
        return -1;
    }
    if (elapsed) {
        int milliseconds = (int)((socketNow() - selectedStart) * 1000.0 + 0.5);
        if (milliseconds < 1) milliseconds = 1;
        *elapsed = milliseconds;
    }
    uint8_t selectedRecord[OG_ADDRESS_RECORD_SIZE];
    memcpy(selectedRecord, addresses + selectedIndex * OG_ADDRESS_RECORD_SIZE,
           OG_ADDRESS_RECORD_SIZE);
    pthread_mutex_lock(&gSocketLock);
    OGCoreDnsEntry *entry = findEntryLocked(host);
    if (entry) {
        entry->preferredFamily = addressFamily(selectedRecord);
        memcpy(entry->lastAddress, selectedRecord, OG_ADDRESS_RECORD_SIZE);
    }
    latencyClearLocked(selectedRecord);
    pthread_mutex_unlock(&gSocketLock);
    return selectedFd;
}

int OGCoreSocketEcho(const char *host, double timeout)
{
    if (!host) return -1;
    if (!(timeout > 0.0)) timeout = 3.0;
    double echoDeadline = socketNow() + timeout;
    uint8_t addresses[OG_ADDRESS_LIMIT * OG_ADDRESS_RECORD_SIZE];
    int count = OGCoreSocketResolve(host, 0, timeout, addresses,
                                    OG_ADDRESS_LIMIT, NULL);
    if (count < 1) return -1;
    int preferred = OGCoreSocketPreferredFamily(host);
    OGCoreSocketOrderAddresses(addresses, count, preferred);
    uint8_t *record = addresses;
    int family = addressFamily(record);
    int protocol = family == AF_INET6 ? 58 : 1;
    int fd = socket(family, SOCK_DGRAM, protocol);
    if (fd < 0 || fd >= 1024) {
        if (fd >= 0) close(fd);
        return -1;
    }
    uint8_t request[24];
    memset(request, 0, sizeof(request));
    request[0] = family == AF_INET6 ? 0x80 : 8;
    uint16_t identifier = (uint16_t)arc4random();
    uint16_t sequence = (uint16_t)arc4random();
    request[4] = (uint8_t)(identifier >> 8);
    request[5] = (uint8_t)identifier;
    request[6] = (uint8_t)(sequence >> 8);
    request[7] = (uint8_t)sequence;
    for (int offset = 8; offset < 24; offset += 4) {
        uint32_t value = arc4random();
        size_t take = sizeof(request) - (size_t)offset;
        if (take > 4) take = 4;
        memcpy(request + offset, &value, take);
    }
    uint32_t sum = 0;
    for (int i = 0; i < 12; i++) sum += ((uint32_t)request[i * 2] << 8) | request[i * 2 + 1];
    while (sum >> 16) sum = (sum & 0xFFFF) + (sum >> 16);
    uint16_t checksum = (uint16_t)~sum;
    request[2] = (uint8_t)(checksum >> 8);
    request[3] = (uint8_t)checksum;
    if (sendto(fd, request, sizeof(request), 0, (const struct sockaddr *)record,
               (socklen_t)addressLength(record)) != (ssize_t)sizeof(request)) {
        close(fd);
        return -1;
    }
    double rttStart = socketNow();
    double deadline = echoDeadline;
    while (1) {
        double now = socketNow();
        double remaining = deadline - now;
        if (remaining <= 0.0) break;
        struct pollfd descriptor;
        descriptor.fd = fd;
        descriptor.events = POLLIN;
        descriptor.revents = 0;
        int waitMilliseconds = (int)(remaining * 1000.0) + 1;
        int polled = poll(&descriptor, 1, waitMilliseconds);
        if (polled < 0) {
            if (errno == EINTR) continue;
            break;
        }
        if (polled == 0) break;
        uint8_t response[1500];
        ssize_t length = recv(fd, response, sizeof(response), 0);
        if (length < 0) {
            if (errno == EINTR || errno == EAGAIN || errno == EWOULDBLOCK) continue;
            break;
        }
        size_t offset = 0;
        if (family == AF_INET && length > 19 && (response[0] & 0xF0) == 0x40) {
            offset = (size_t)((response[0] & 0x0F) * 4);
        }
        if ((size_t)length < offset + 24) continue;
        uint8_t expectedType = family == AF_INET6 ? 129 : 0;
        if (response[offset] != expectedType) continue;
        if (response[offset + 6] != request[6] || response[offset + 7] != request[7]) continue;
        if (memcmp(response + offset + 8, request + 8, 16) != 0) continue;
        int milliseconds = (int)((socketNow() - rttStart) * 1000.0 + 0.5);
        if (milliseconds < 1) milliseconds = 1;
        close(fd);
        return milliseconds;
    }
    close(fd);
    return -1;
}

int OGCoreSendSOCKSReply(int fd, int reply, uint16_t port)
{
    uint8_t response[10] = {
        5, (uint8_t)reply, 0, 1, 127, 0, 0, 1,
        (uint8_t)(port >> 8), (uint8_t)port
    };
    size_t written = 0;
    while (written < sizeof(response)) {
        ssize_t count = OGCoreSocketSend(fd, response + written, sizeof(response) - written);
        if (count > 0) {
            written += (size_t)count;
            continue;
        }
        if (count < 0 && errno == EINTR) continue;
        return 0;
    }
    return 1;
}

int OGCoreOpenSOCKSDatagramSocket(uint16_t *port)
{
    if (!port) return -1;
    int fd = socket(AF_INET, SOCK_DGRAM, 0);
    if (fd < 0) return -1;
    int flags = fcntl(fd, F_GETFL, 0);
    if (flags < 0 ||
        fcntl(fd, F_SETFL, flags | O_NONBLOCK) != 0 ||
        fcntl(fd, F_SETFD, FD_CLOEXEC) != 0) {
        close(fd);
        return -1;
    }
    struct sockaddr_in address;
    memset(&address, 0, sizeof(address));
    address.sin_family = AF_INET;
    address.sin_port = 0;
    address.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
    if (bind(fd, (const struct sockaddr *)&address, sizeof(address)) != 0) {
        close(fd);
        return -1;
    }
    struct sockaddr_in local;
    socklen_t localLength = sizeof(local);
    if (getsockname(fd, (struct sockaddr *)&local, &localLength) != 0) {
        close(fd);
        return -1;
    }
    int buffer = 0x40000;
    setsockopt(fd, SOL_SOCKET, SO_RCVBUF, &buffer, sizeof(buffer));
    setsockopt(fd, SOL_SOCKET, SO_SNDBUF, &buffer, sizeof(buffer));
    *port = ntohs(local.sin_port);
    return fd;
}

int OGCoreParseSOCKSDatagram(const void *datagram, size_t length,
                             OGCoreSOCKSRequest *request)
{
    if (!datagram || !request || length < 10) return 0;
    const uint8_t *bytes = (const uint8_t *)datagram;
    if (bytes[0] != 0 || bytes[1] != 0 || bytes[2] != 0) return 0;
    memset(request, 0, sizeof(*request));
    request->kind = 3;
    size_t offset = 0;
    if (bytes[3] == 1) {
        snprintf(request->host, sizeof(request->host), "%u.%u.%u.%u",
                 bytes[4], bytes[5], bytes[6], bytes[7]);
        offset = 8;
    } else if (bytes[3] == 3) {
        size_t domainLength = bytes[4];
        if (domainLength == 0 || domainLength + 7 > length) return 0;
        if (memchr(bytes + 5, 0, domainLength)) return 0;
        memcpy(request->host, bytes + 5, domainLength);
        offset = domainLength + 5;
    } else if (bytes[3] == 4) {
        if (length < 22) return 0;
        if (!inet_ntop(AF_INET6, bytes + 4, request->host, sizeof(request->host))) return 0;
        offset = 20;
    } else {
        return 0;
    }
    if (offset + 2 > length) return 0;
    uint16_t port = (uint16_t)(((uint16_t)bytes[offset] << 8) | bytes[offset + 1]);
    if (port == 0) return 0;
    request->port = port;
    return (int)(offset + 2);
}

int OGCoreWriteSOCKSDatagramHeader(uint8_t *buffer, unsigned int capacity,
                                   const char *host, uint16_t port)
{
    if (!buffer || !host || capacity < 10) return 0;
    size_t hostLength = strlen(host);
    if (hostLength == 0) return 0;
    buffer[0] = 0;
    buffer[1] = 0;
    buffer[2] = 0;
    uint8_t address[16];
    int offset;
    if (inet_pton(AF_INET, host, address) == 1) {
        buffer[3] = 1;
        memcpy(buffer + 4, address, 4);
        offset = 8;
    } else if (capacity >= 22 && inet_pton(AF_INET6, host, address) == 1) {
        buffer[3] = 4;
        memcpy(buffer + 4, address, 16);
        offset = 20;
    } else {
        if (hostLength > 255 || hostLength + 7 > capacity) return 0;
        buffer[3] = 3;
        buffer[4] = (uint8_t)hostLength;
        memcpy(buffer + 5, host, hostLength);
        offset = (int)hostLength + 5;
    }
    buffer[offset] = (uint8_t)(port >> 8);
    buffer[offset + 1] = (uint8_t)port;
    return offset + 2;
}

void *OGCoreSetLogSink(void *sink)
{
    gLogSink = sink;
    return sink;
}
