#include "VLRequest.h"

#include <errno.h>
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/time.h>
#include <time.h>

#include "OGCoreHuffman.h"

static uint32_t vl_random_between(uint32_t low, uint32_t high)
{
    if (high > low)
        low += arc4random_uniform(high - low + 1);
    return low;
}

static int vl_string_reserve(VLString *string, size_t needed)
{
    size_t capacity;
    char *data;

    if (string->error != 0)
        return 0;
    if (needed <= string->capacity)
        return 1;
    capacity = string->capacity != 0 ? string->capacity : 256;
    while (capacity < needed) {
        if (capacity > SIZE_MAX / 2) {
            string->error = 1;
            return 0;
        }
        capacity *= 2;
    }
    data = (char *)realloc(string->data, capacity);
    if (data == NULL) {
        string->error = 1;
        return 0;
    }
    string->data = data;
    string->capacity = capacity;
    return 1;
}

static int vl_string_append(VLString *string, const void *bytes, size_t length)
{
    if (string->error != 0)
        return 0;
    if (length > SIZE_MAX - string->length - 1) {
        string->error = 1;
        return 0;
    }
    if (!vl_string_reserve(string, string->length + length + 1))
        return 0;
    if (length != 0)
        memcpy(string->data + string->length, bytes, length);
    string->length += length;
    string->data[string->length] = '\0';
    return 1;
}

static int vl_string_append_cstr(VLString *string, const char *text)
{
    return vl_string_append(string, text, text != NULL ? strlen(text) : 0);
}

static void vl_string_free(VLString *string)
{
    free(string->data);
    memset(string, 0, sizeof(*string));
}

static void vl_ua_init(void);

static pthread_once_t vl_ua_once = PTHREAD_ONCE_INIT;
static char vl_ua_chrome[160];
static char vl_ua_firefox[160];
static char vl_ua_edge[192];

static void vl_ua_init(void)
{
    struct timeval now;
    long days;
    long chrome_version;
    long firefox_version;

    gettimeofday(&now, NULL);
    days = (long)(now.tv_sec / 86400);
    chrome_version = (days - 20536) / 35 + 144;
    if (days - 20536 < -34)
        chrome_version = 144;
    snprintf(vl_ua_chrome, sizeof(vl_ua_chrome),
             "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 "
             "(KHTML, like Gecko) Chrome/%ld.0.0.0 Safari/537.36",
             chrome_version);
    firefox_version = (days - 19975) / 30 + 128;
    if (days - 19975 < -29)
        firefox_version = 128;
    snprintf(vl_ua_firefox, sizeof(vl_ua_firefox),
             "Mozilla/5.0 (Windows NT 10.0; Win64; x64; rv:%ld.0) "
             "Gecko/20100101 Firefox/%ld.0",
             firefox_version, firefox_version);
    snprintf(vl_ua_edge, sizeof(vl_ua_edge), "%s Edg/%ld.0.0.0",
             vl_ua_chrome, chrome_version);
}

const char *VLUserAgentChrome(void)
{
    pthread_once(&vl_ua_once, vl_ua_init);
    return vl_ua_chrome;
}

const char *VLUserAgentFirefox(void)
{
    pthread_once(&vl_ua_once, vl_ua_init);
    return vl_ua_firefox;
}

const char *VLUserAgentEdge(void)
{
    pthread_once(&vl_ua_once, vl_ua_init);
    return vl_ua_edge;
}

void VLRequestClear(VLRequest *request)
{
    memset(request, 0, sizeof(*request));
}

void VLRequestFree(VLRequest *request)
{
    int i;

    if (request == NULL)
        return;
    vl_string_free(&request->path);
    vl_string_free(&request->cookie);
    for (i = 0; i < request->headerCount; ++i) {
        free(request->headers[i].value);
        request->headers[i].value = NULL;
    }
    memset(request, 0, sizeof(*request));
}

int VLRequestHasHeader(const VLRequest *request, const char *name)
{
    int i;

    for (i = 0; i < request->headerCount; ++i) {
        if (strcasecmp(request->headers[i].name, name) == 0)
            return 1;
    }
    return 0;
}

int VLRequestSetHeader(VLRequest *request, const char *name, const char *value)
{
    int i;
    size_t length;
    char *copy;

    if (request->error != 0 || name == NULL)
        return 0;
    if (value == NULL)
        value = "";
    for (i = 0; i < request->headerCount; ++i) {
        if (strcasecmp(request->headers[i].name, name) == 0) {
            copy = strdup(value);
            if (copy == NULL) {
                request->error = 1;
                return 0;
            }
            free(request->headers[i].value);
            request->headers[i].value = copy;
            return 1;
        }
    }
    length = strlen(name);
    if (request->headerCount != 48 && length <= 63) {
        char *slot = request->headers[request->headerCount].name;
        size_t j;

        for (j = 0; j <= length; ++j) {
            char c = name[j];
            if ((unsigned char)(c - 'A') <= 0x19u)
                c = (char)(c + 32);
            slot[j] = c;
        }
        copy = strdup(value);
        request->headers[request->headerCount].value = copy;
        if (copy != NULL) {
            request->headerCount += 1;
            return 1;
        }
    }
    request->error = 1;
    return 0;
}

static int vl_base64_encode(const uint8_t *input, size_t length, char **output)
{
    static const char alphabet[] =
        "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    size_t capacity = (length / 3) * 4 + 4;
    char *buffer;
    size_t source = 0;
    size_t target = 0;

    buffer = (char *)malloc(capacity + 1);
    if (buffer == NULL)
        return 0;
    while (source < length) {
        size_t remaining = length - source;
        uint32_t value = 0;
        size_t take = remaining > 2 ? 4 : remaining + 1;

        value = (uint32_t)input[source] << 16;
        if (remaining >= 2)
            value |= (uint32_t)input[source + 1] << 8;
        if (remaining >= 3)
            value |= (uint32_t)input[source + 2];
        buffer[target++] = alphabet[(value >> 18) & 0x3F];
        buffer[target++] = alphabet[(value >> 12) & 0x3F];
        buffer[target++] = alphabet[(value >> 6) & 0x3F];
        buffer[target++] = alphabet[value & 0x3F];
        target -= 4 - take;
        source += 3;
    }
    buffer[target] = '\0';
    *output = buffer;
    return 1;
}

static int vl_build_padding(const VLTransportOptionsC *options, int padLength,
                            char **output, int *outputLength, int *error)
{
    static const char alphabet[] =
        "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz";
    VLString padding = {0};
    int generatedLength;

    *output = NULL;
    *outputLength = 0;
    if (options->paddingObfsMode != 0 && options->paddingMethod != 0) {
        uint32_t count = (uint32_t)(2 * (5 * padLength) + 7) >> 3;
        char next = 'X';
        int attempt;

        if (count == 0)
            count = 1;
        for (generatedLength = 0; (uint32_t)generatedLength < count; ++generatedLength) {
            char value = alphabet[arc4random() % 0x3Eu];
            if (!vl_string_append(&padding, &value, 1))
                break;
        }
        for (attempt = 0; attempt < 150; ++attempt) {
            int64_t difference;

            if (padding.error != 0)
                break;
            difference = (int64_t)OGCoreHuffmanEncodedLength(
                             (const uint8_t *)padding.data, padding.length) -
                         (int64_t)padLength;
            if ((uint32_t)(difference + 2) < 5u)
                break;
            if (difference >= 0) {
                if (padding.length < 2)
                    break;
                padding.length -= 1;
                if (padding.data != NULL)
                    padding.data[padding.length] = '\0';
            } else {
                if (!vl_string_append(&padding, &next, 1))
                    break;
                next = next == 'X' ? 'Z' : 'X';
            }
        }
        *output = padding.data;
        *outputLength = (int)padding.length;
        if (padding.error != 0) {
            free(padding.data);
            *output = NULL;
            *outputLength = 0;
            *error = 1;
        }
        return padding.error == 0;
    }
    if (padLength < 0)
        padLength = 0;
    *output = (char *)malloc((size_t)padLength + 1);
    if (*output == NULL) {
        *error = 1;
        return 0;
    }
    memset(*output, 'X', (size_t)padLength);
    (*output)[padLength] = '\0';
    *outputLength = padLength;
    return 1;
}

static void vl_append_query_item(VLString *query, const char *key, const char *value)
{
    if (query->length != 0)
        vl_string_append(query, "&", 1);
    vl_string_append_cstr(query, key);
    vl_string_append(query, "=", 1);
    vl_string_append_cstr(query, value);
}

static void vl_append_cookie_item(VLString *cookie, const char *key, const char *value)
{
    if (cookie->length != 0)
        vl_string_append(cookie, "; ", 2);
    vl_string_append_cstr(cookie, key);
    vl_string_append(cookie, "=", 1);
    vl_string_append_cstr(cookie, value);
}

int VLRequestBuild(const VLTransportOptionsC *options, VLRequest *request,
                   const char *method, const char *session, const char *sequence,
                   int upload, const void *body, size_t bodyLength)
{
    VLRequest *out = request;
    VLString query = {0};
    VLString path = {0};
    VLString url = {0};
    char *padding = NULL;
    int paddingLength = 0;
    int paddingError = 0;
    const char *scheme = options->secure != 0 ? "https" : "http";
    const char *browser = NULL;
    int customUserAgent = 0;
    int headerCount = options->headerCount;
    int i;

    if (headerCount > 16)
        headerCount = 16;
    memset(out, 0, sizeof(*out));
    snprintf(out->method, sizeof(out->method), "%s", method != NULL ? method : "");
    if (!vl_string_append_cstr(&path, options->path))
        out->error = 1;
    if (!vl_string_append_cstr(&query, options->query))
        out->error = 1;

    for (i = 0; i < headerCount; ++i) {
        const char *name = options->headerNames[i];
        const char *value = options->headerValues[i];

        if (strcasecmp(name, "user-agent") == 0) {
            if (strcmp(value, "chrome") == 0 ||
                strcmp(value, "firefox") == 0 ||
                strcmp(value, "safari") == 0 ||
                strcmp(value, "edge") == 0) {
                browser = value;
                continue;
            }
            VLRequestSetHeader(out, name, value);
            customUserAgent = 1;
            continue;
        }
        VLRequestSetHeader(out, name, value);
    }
    if (!customUserAgent) {
        const char *agent;

        if (browser != NULL && strcasecmp(browser, "firefox") == 0)
            agent = VLUserAgentFirefox();
        else if (browser != NULL && strcasecmp(browser, "edge") == 0)
            agent = VLUserAgentEdge();
        else
            agent = VLUserAgentChrome();
        VLRequestSetHeader(out, "user-agent", agent);
        VLRequestSetHeader(out, "accept-language", "en-US,en;q=0.9");
        VLRequestSetHeader(out, "sec-fetch-mode", "cors");
        VLRequestSetHeader(out, "sec-fetch-dest", "empty");
        VLRequestSetHeader(out, "sec-fetch-site", "same-origin");
        if (!VLRequestHasHeader(out, "priority"))
            VLRequestSetHeader(out, "priority", "u=1, i");
    }

    if (body != NULL && bodyLength != 0) {
        char *encoded = NULL;

        if (!vl_base64_encode((const uint8_t *)body, bodyLength, &encoded)) {
            out->error = 1;
        } else {
            size_t offset = 0;
            size_t encodedLength = strlen(encoded);
            int index = 0;

            while (offset < encodedLength) {
                int chunkSize = (int)vl_random_between(
                    (uint32_t)options->postChunkSize.low,
                    (uint32_t)options->postChunkSize.high);
                size_t remaining = encodedLength - offset;
                char *chunk;
                char name[96];

                if (chunkSize < 64)
                    chunkSize = 64;
                if ((size_t)chunkSize > remaining)
                    chunkSize = (int)remaining;
                if (chunkSize <= 0)
                    break;
                chunk = (char *)malloc((size_t)chunkSize + 1);
                if (chunk == NULL) {
                    out->error = 1;
                    break;
                }
                memcpy(chunk, encoded + offset, (size_t)chunkSize);
                chunk[chunkSize] = '\0';
                if (options->dataPlacement == 3) {
                    snprintf(name, sizeof(name), "%s_%d", options->dataKey, index);
                    if (out->cookie.length != 0)
                        vl_string_append(&out->cookie, "; ", 2);
                    vl_string_append_cstr(&out->cookie, name);
                    vl_string_append(&out->cookie, "=", 1);
                    vl_string_append(&out->cookie, chunk, (size_t)chunkSize);
                } else {
                    snprintf(name, sizeof(name), "%s-%d", options->dataKey, index);
                    VLRequestSetHeader(out, name, chunk);
                }
                free(chunk);
                offset += (size_t)chunkSize;
                index += 1;
                if (out->error != 0)
                    break;
            }
            free(encoded);
        }
    }

    {
        int padLength = (int)vl_random_between(
            (uint32_t)options->paddingBytes.low,
            (uint32_t)options->paddingBytes.high);

        vl_build_padding(options, padLength, &padding, &paddingLength, &paddingError);
    }

    if (options->paddingObfsMode == 0 || options->paddingPlacement == 4) {
        const char *key = options->paddingObfsMode == 0 ? "x_padding" : options->paddingKey;
        const char *header = options->paddingObfsMode == 0 ? "Referer" : options->paddingHeader;

        vl_string_append_cstr(&url, scheme);
        vl_string_append_cstr(&url, "://");
        vl_string_append_cstr(&url, options->authority);
        vl_string_append_cstr(&url, path.data != NULL ? path.data : "/");
        vl_string_append(&url, "?", 1);
        vl_string_append_cstr(&url, key);
        vl_string_append(&url, "=", 1);
        vl_string_append_cstr(&url, padding != NULL ? padding : "");
        if (url.error != 0)
            out->error = 1;
        else
            VLRequestSetHeader(out, header, url.data);
    } else if (options->paddingPlacement == 1) {
        vl_append_query_item(&query, options->paddingKey, padding != NULL ? padding : "");
    } else if (options->paddingPlacement == 2) {
        if (padding != NULL)
            VLRequestSetHeader(out, options->paddingHeader, padding);
    } else if (options->paddingPlacement == 3) {
        vl_append_cookie_item(&out->cookie, options->paddingKey, padding != NULL ? padding : "");
    }

    if (session != NULL && session[0] != '\0') {
        switch (options->sessionPlacement) {
            case 3:
                vl_append_cookie_item(&out->cookie, options->sessionKey, session);
                break;
            case 2:
                VLRequestSetHeader(out, options->sessionKey, session);
                break;
            case 1:
                vl_append_query_item(&query, options->sessionKey, session);
                break;
            default:
                if (path.length == 0 || path.data[path.length - 1] != '/')
                    vl_string_append(&path, "/", 1);
                vl_string_append_cstr(&path, session);
                break;
        }
    }
    if (sequence != NULL && sequence[0] != '\0') {
        switch (options->sequencePlacement) {
            case 3:
                vl_append_cookie_item(&out->cookie, options->sequenceKey, sequence);
                break;
            case 2:
                VLRequestSetHeader(out, options->sequenceKey, sequence);
                break;
            case 1:
                vl_append_query_item(&query, options->sequenceKey, sequence);
                break;
            default:
                if (path.length == 0 || path.data[path.length - 1] != '/')
                    vl_string_append(&path, "/", 1);
                vl_string_append_cstr(&path, sequence);
                break;
        }
    }

    if (upload != 0 && options->noGRPCHeader == 0)
        VLRequestSetHeader(out, "content-type", "application/grpc");
    if (out->cookie.length != 0)
        VLRequestSetHeader(out, "cookie", out->cookie.data);

    vl_string_append_cstr(&out->path, path.length != 0 ? path.data : "/");
    if (query.length != 0) {
        vl_string_append(&out->path, "?", 1);
        vl_string_append(&out->path, query.data, query.length);
    }
    if (path.error != 0 || query.error != 0 || url.error != 0 ||
        out->cookie.error != 0 || out->path.error != 0 || paddingError != 0)
        out->error = 1;

    free(padding);
    vl_string_free(&url);
    vl_string_free(&query);
    vl_string_free(&path);
    if (out->error != 0)
        return 0;
    return 1;
}

int VLHTTPWriteRequest(const OGCoreH2Callbacks *callbacks, const VLRequest *request,
                       const char *authority, const char *extraHeaders,
                       const void *body, size_t bodyLength)
{
    VLString message = {0};
    int i;
    int result = 0;

    vl_string_append_cstr(&message, request->method);
    vl_string_append(&message, " ", 1);
    vl_string_append_cstr(&message, request->path.data != NULL ? request->path.data : "");
    vl_string_append_cstr(&message, " HTTP/1.1\r\nHost: ");
    vl_string_append_cstr(&message, authority != NULL ? authority : "");
    vl_string_append_cstr(&message, "\r\n");
    for (i = 0; i < request->headerCount; ++i) {
        vl_string_append_cstr(&message, request->headers[i].name);
        vl_string_append_cstr(&message, ": ");
        vl_string_append_cstr(&message, request->headers[i].value);
        vl_string_append_cstr(&message, "\r\n");
    }
    if (extraHeaders != NULL)
        vl_string_append_cstr(&message, extraHeaders);
    vl_string_append_cstr(&message, "\r\n");
    if (body != NULL && bodyLength != 0)
        vl_string_append(&message, body, bodyLength);
    if (message.error == 0 && callbacks != NULL && callbacks->write != NULL)
        result = callbacks->write(callbacks->context, message.data, message.length) != 0;
    vl_string_free(&message);
    return result;
}

int VLHTTPWriteChunk(const OGCoreH2Callbacks *callbacks, const void *data, size_t length)
{
    char header[24];
    int headerLength;
    char *message;
    int result = 0;

    headerLength = snprintf(header, sizeof(header), "%zx\r\n", length);
    message = (char *)malloc((size_t)headerLength + length + 2);
    if (message == NULL)
        return 0;
    memcpy(message, header, (size_t)headerLength);
    if (length != 0)
        memcpy(message + headerLength, data, length);
    message[headerLength + length] = '\r';
    message[headerLength + length + 1] = '\n';
    if (callbacks != NULL && callbacks->write != NULL)
        result = callbacks->write(callbacks->context, message,
                                  (size_t)headerLength + length + 2);
    free(message);
    return result;
}

void VLHTTPResponseReset(VLHTTPResponseState *state)
{
    state->state = 0;
    state->headerLength = 0;
    state->lineLength = 0;
    state->status = 0;
    state->remaining = 0;
    state->header[0] = '\0';
    state->line[0] = '\0';
}

static void vl_http_parse_headers(VLHTTPResponseState *state)
{
    char *line;
    int chunked = 0;
    int64_t contentLength = -1;

    state->header[state->headerLength] = '\0';
    line = strchr(state->header, '\r');
    if (line == NULL)
        line = state->header + state->headerLength;
    else
        line += 2;
    while (*line != '\0' && !(line[0] == '\r' && line[1] == '\n')) {
        char *end = strstr(line, "\r\n");
        char *colon;
        char *value;

        if (end == NULL)
            break;
        colon = strchr(line, ':');
        if (colon != NULL && colon < end) {
            value = colon + 1;
            while (*value == ' ' || *value == '\t')
                ++value;
            if (colon - line == 14 && strncasecmp(line, "content-length", 14) == 0) {
                char *stop = NULL;
                long long parsed = strtoll(value, &stop, 10);
                if (stop != value)
                    contentLength = (int64_t)parsed;
            } else if (colon - line == 17 &&
                       strncasecmp(line, "transfer-encoding", 17) == 0) {
                size_t span = (size_t)(end - value);
                size_t j;
                for (j = 0; j + 7 <= span; ++j) {
                    if (strncasecmp(value + j, "chunked", 7) == 0) {
                        chunked = 1;
                        break;
                    }
                }
            }
        }
        line = end + 2;
    }
    state->lineLength = 0;
    if (chunked != 0) {
        state->state = 2;
    } else if (contentLength < 0) {
        if (state->status == 204 || state->status == 304 ||
            (state->status >= 100 && state->status <= 199))
            state->state = 7;
        else
            state->state = 6;
    } else {
        state->remaining = contentLength;
        state->state = contentLength != 0 ? 1 : 7;
    }
    if (state->status == 100) {
        state->state = 0;
        state->headerLength = 0;
        state->lineLength = 0;
        state->remaining = 0;
    }
}

size_t VLHTTPResponseParse(VLHTTPResponseState *state, const uint8_t *data, size_t length,
                           VLHTTPDataCallback callback, void *context, int *error)
{
    size_t position = 0;

    *error = 0;
    while (position < length) {
        size_t start = position;
        int byte = data[position];

        switch (state->state) {
            case 0:
                if (state->headerLength + 1 >= 0x4000) {
                    *error = 1;
                    return position;
                }
                state->header[state->headerLength++] = (char)byte;
                position += 1;
                if (state->headerLength >= 4 &&
                    memcmp(state->header + state->headerLength - 4, "\r\n\r\n", 4) == 0) {
                    char *space;
                    int status;

                    state->header[state->headerLength] = '\0';
                    if (strncmp(state->header, "HTTP/1.", 7) != 0 ||
                        (space = strchr(state->header, ' ')) == NULL) {
                        *error = 1;
                        return position;
                    }
                    status = atoi(space + 1);
                    state->status = status;
                    vl_http_parse_headers(state);
                }
                break;
            case 1: {
                size_t remaining = length - position;
                size_t count;

                if (state->remaining < (int64_t)remaining)
                    remaining = (size_t)state->remaining;
                count = remaining;
                if (callback != NULL && count != 0) {
                    if (callback(context, data + position, count) == 0) {
                        *error = 1;
                        return start;
                    }
                }
                position += count;
                state->remaining -= (int64_t)count;
                if (state->remaining == 0)
                    state->state = 7;
                break;
            }
            case 2:
            case 5:
                if (state->lineLength >= 0x7F) {
                    *error = 1;
                    return start;
                }
                state->line[state->lineLength++] = (char)byte;
                position += 1;
                if (state->lineLength < 2)
                    break;
                if (state->line[state->lineLength - 2] != '\r' ||
                    state->line[state->lineLength - 1] != '\n')
                    break;
                state->line[state->lineLength - 2] = '\0';
                if (state->state == 5) {
                    if (state->lineLength == 2)
                        state->state = 7;
                    else
                        state->state = 5;
                } else {
                    char *end = NULL;
                    unsigned long long value = strtoull(state->line, &end, 16);
                    if (end == state->line) {
                        *error = 1;
                        return position;
                    }
                    state->remaining = (int64_t)value;
                    state->state = value == 0 ? 5 : 3;
                }
                state->lineLength = 0;
                break;
            case 3: {
                size_t remaining = length - position;
                size_t count;

                if (state->remaining < (int64_t)remaining)
                    remaining = (size_t)state->remaining;
                count = remaining;
                if (callback != NULL && count != 0) {
                    if (callback(context, data + position, count) == 0) {
                        *error = 1;
                        return start;
                    }
                }
                position += count;
                state->remaining -= (int64_t)count;
                if (state->remaining == 0)
                    state->state = 4;
                break;
            }
            case 4:
                if (state->lineLength >= 2) {
                    *error = 1;
                    return start;
                }
                state->line[state->lineLength++] = (char)byte;
                position += 1;
                if (state->lineLength != 2)
                    break;
                if (state->line[0] != '\r' || state->line[1] != '\n') {
                    *error = 1;
                    return position;
                }
                state->lineLength = 0;
                state->state = 2;
                break;
            case 6:
                if (callback != NULL && position < length) {
                    if (callback(context, data + position, length - position) == 0) {
                        *error = 1;
                        return start;
                    }
                }
                position = length;
                break;
            case 7:
                return position;
            default:
                position += 1;
                break;
        }
    }
    return position;
}
