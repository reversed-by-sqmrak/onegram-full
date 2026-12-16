#import "OGPythonBridge.h"

#if OG_PLUGINS_AVAILABLE

#import "OGPluginHooks.h"
#import "OGPluginHost.h"
#import "OGGraphicsPresentation.h"

#include <pthread.h>
#include <string.h>

NSString *const OGPluginsEventNotification = @"OGPluginsEventNotification";
NSString *const OGPluginsEventNameKey = @"name";
NSString *const OGPluginsEventPayloadKey = @"payload";

static PyObject *OGPythonHandlerObject = NULL;
static PyObject *OGPythonHandlerNames = NULL;
static PyObject *OGPythonAuditGate = NULL;
static id<OGPluginHost> OGPythonHost = nil;
static pthread_mutex_t OGPythonRequestsLock = PTHREAD_MUTEX_INITIALIZER;
static NSMutableDictionary *OGPythonRequests = nil;
static long long OGPythonNextRequest = 1;

@interface OGPythonPendingRequest : NSObject
{
@public
    PyObject *_callback;
    id _token;
    bool _finished;
}

@end

@implementation OGPythonPendingRequest

@end

void OGPluginsSetHost(id<OGPluginHost> host)
{
    pthread_mutex_lock(&OGPythonRequestsLock);
    OGPythonHost = host;
    pthread_mutex_unlock(&OGPythonRequestsLock);
}

id<OGPluginHost> OGPluginsHost(void)
{
    pthread_mutex_lock(&OGPythonRequestsLock);
    id<OGPluginHost> host = OGPythonHost;
    pthread_mutex_unlock(&OGPythonRequestsLock);
    return host;
}
static pthread_mutex_t OGPythonQueuesLock = PTHREAD_MUTEX_INITIALIZER;
static NSMutableDictionary *OGPythonQueues = nil;

static NSString *OGPythonStringFromObject(PyObject *object)
{
    if (object == NULL)
        return nil;
    PyObject *text = PyObject_Str(object);
    if (text == NULL)
    {
        PyErr_Clear();
        return nil;
    }
    const char *utf8 = PyUnicode_AsUTF8(text);
    NSString *result = utf8 != NULL ? [[NSString alloc] initWithUTF8String:utf8] : nil;
    if (utf8 == NULL)
        PyErr_Clear();
    Py_DECREF(text);
    return result;
}

PyObject *OGPythonStringFromNSString(NSString *string)
{
    if (string == nil)
        Py_RETURN_NONE;
    NSUInteger length = [string length];
    if (length == 0)
        return PyUnicode_FromStringAndSize("", 0);
    if (length >= 0x40000000UL)
        return PyErr_NoMemory();
    unichar *characters = PyMem_Malloc((size_t)length * sizeof(unichar));
    if (characters == NULL)
        return PyErr_NoMemory();
    [string getCharacters:characters range:NSMakeRange(0, length)];
    int byteOrder = -1;
    PyObject *result = PyUnicode_DecodeUTF16((const char *)characters, (Py_ssize_t)(length * sizeof(unichar)), "surrogatepass", &byteOrder);
    PyMem_Free(characters);
    return result;
}

static int OGPythonAuditHook(const char *event, PyObject *arguments, void *userData)
{
    (void)userData;
    PyObject *gate = OGPythonAuditGate;
    if (gate == NULL || event == NULL)
        return 0;
    unsigned char first = (unsigned char)event[0];
    if (first < '_' || first - '_' > 0x14)
        return 0;
    if (((1U << (first - '_')) & 0x130011U) == 0)
        return 0;
    static const char *const events[] = {
        "socket.connect", "socket.bind", "socket.sendto", "socket.sendmsg",
        "socket.getaddrinfo", "socket.gethostbyname", "socket.gethostbyaddr", "socket.getnameinfo",
        "subprocess.Popen", "os.system", "os.exec", "os.posix_spawn", "os.spawn",
        "os.fork", "os.forkpty", "pty.spawn", "ctypes.dlopen", "ctypes.dlsym",
        "ctypes.dlsym/handle", "ctypes.PyObj_FromPtr", "_thread.start_new_thread"
    };
    bool known = false;
    for (size_t index = 0; index < sizeof(events) / sizeof(events[0]); index++)
    {
        if (strcmp(event, events[index]) == 0)
        {
            known = true;
            break;
        }
    }
    if (!known)
        return 0;
    Py_INCREF(gate);
    PyObject *result = PyObject_CallFunction(gate, "sO", event, arguments);
    Py_DECREF(gate);
    if (result == NULL)
        return -1;
    Py_DECREF(result);
    return 0;
}

bool OGPythonAuditInstall(void)
{
    return PySys_AddAuditHook(OGPythonAuditHook, NULL) == 0;
}

PyObject *OGPythonAuditSetGate(PyObject *self, PyObject *gate)
{
    (void)self;
    if (!PyCallable_Check(gate))
    {
        PyErr_SetString(PyExc_TypeError, "The capability gate must be callable");
        return NULL;
    }
    if (OGPythonAuditGate != NULL)
    {
        PyErr_SetString(PyExc_RuntimeError, "The capability gate is already installed");
        return NULL;
    }
    Py_INCREF(gate);
    OGPythonAuditGate = gate;
    Py_RETURN_NONE;
}

void OGPythonLog(NSInteger priority, NSString *tag, NSString *text)
{
    static const char levels[] = "??VDIWEA";
    char level = priority >= 0 && priority < (NSInteger)(sizeof(levels) - 1) ? levels[priority] : 'I';
    NSLog(@"%c %@: %@", level, tag ?: @"pysdk", text ?: @"");
}

static PyObject *OGPythonNativeType(void)
{
    static PyObject *type = NULL;
    if (type == NULL)
    {
        PyObject *module = PyImport_ImportModule("onegram.objc.runtime");
        type = module != NULL ? PyObject_GetAttrString(module, "ObjCInstance") : NULL;
        Py_XDECREF(module);
        if (type == NULL)
            PyErr_Clear();
    }
    return type;
}

static PyObject *OGPythonNativeObject(id object)
{
    PyObject *type = OGPythonNativeType();
    if (type == NULL)
        return PyUnicode_FromString([[object description] UTF8String]);
    PyObject *pointer = PyLong_FromVoidPtr((__bridge void *)object);
    if (pointer == NULL)
        return NULL;
    PyObject *result = PyObject_CallFunctionObjArgs(type, pointer, NULL);
    Py_DECREF(pointer);
    return result;
}

static id OGPythonForeignObject(PyObject *object)
{
    PyObject *type = OGPythonNativeType();
    if (type != NULL && PyObject_TypeCheck(object, (PyTypeObject *)type))
    {
        PyObject *pointer = PyObject_GetAttrString(object, "pointer");
        void *address = pointer != NULL ? PyLong_AsVoidPtr(pointer) : NULL;
        Py_XDECREF(pointer);
        if (PyErr_Occurred())
        {
            PyErr_Clear();
            return nil;
        }
        return (__bridge id)address;
    }
    return OGPythonStringFromObject(object);
}

PyObject *OGPythonFromFoundation(id object)
{
    if (object == nil || object == [NSNull null])
        Py_RETURN_NONE;
    if ([object isKindOfClass:[NSString class]])
        return PyUnicode_FromString([(NSString *)object UTF8String]);
    if ([object isKindOfClass:[NSNumber class]])
    {
        NSNumber *number = object;
        if (CFGetTypeID((__bridge CFTypeRef)number) == CFBooleanGetTypeID())
            return PyBool_FromLong([number boolValue]);
        const char *type = [number objCType];
        if (strcmp(type, @encode(float)) == 0 || strcmp(type, @encode(double)) == 0)
            return PyFloat_FromDouble([number doubleValue]);
        if (strcmp(type, @encode(unsigned long long)) == 0 || strcmp(type, @encode(unsigned long)) == 0)
            return PyLong_FromUnsignedLongLong([number unsignedLongLongValue]);
        return PyLong_FromLongLong([number longLongValue]);
    }
    if ([object isKindOfClass:[NSData class]])
    {
        NSData *data = object;
        return PyBytes_FromStringAndSize(data.bytes, (Py_ssize_t)data.length);
    }
    if ([object isKindOfClass:[NSArray class]])
    {
        NSArray *array = object;
        PyObject *list = PyList_New((Py_ssize_t)array.count);
        if (list == NULL)
            return NULL;
        Py_ssize_t index = 0;
        for (id item in array)
        {
            PyObject *value = OGPythonFromFoundation(item);
            if (value == NULL)
            {
                Py_DECREF(list);
                return NULL;
            }
            PyList_SET_ITEM(list, index++, value);
        }
        return list;
    }
    if ([object isKindOfClass:[NSDictionary class]])
    {
        NSDictionary *dictionary = object;
        PyObject *result = PyDict_New();
        if (result == NULL)
            return NULL;
        for (id key in dictionary)
        {
            PyObject *pythonKey = OGPythonFromFoundation(key);
            PyObject *pythonValue = pythonKey != NULL ? OGPythonFromFoundation(dictionary[key]) : NULL;
            if (pythonValue == NULL || PyDict_SetItem(result, pythonKey, pythonValue) != 0)
            {
                Py_XDECREF(pythonKey);
                Py_XDECREF(pythonValue);
                Py_DECREF(result);
                return NULL;
            }
            Py_DECREF(pythonKey);
            Py_DECREF(pythonValue);
        }
        return result;
    }
    return OGPythonNativeObject(object);
}

id OGPythonToFoundation(PyObject *object)
{
    if (object == NULL || object == Py_None)
        return nil;
    if (PyBool_Check(object))
        return @(object == Py_True);
    if (PyLong_Check(object))
    {
        int overflow = 0;
        long long value = PyLong_AsLongLongAndOverflow(object, &overflow);
        if (overflow > 0)
        {
            unsigned long long unsignedValue = PyLong_AsUnsignedLongLong(object);
            if (PyErr_Occurred())
            {
                PyErr_Clear();
                return nil;
            }
            return @(unsignedValue);
        }
        if (overflow < 0 || (value == -1 && PyErr_Occurred()))
        {
            PyErr_Clear();
            return nil;
        }
        return @(value);
    }
    if (PyFloat_Check(object))
        return @(PyFloat_AsDouble(object));
    if (PyUnicode_Check(object))
    {
        const char *utf8 = PyUnicode_AsUTF8(object);
        if (utf8 == NULL)
        {
            PyErr_Clear();
            return nil;
        }
        return [[NSString alloc] initWithUTF8String:utf8];
    }
    if (PyBytes_Check(object))
        return [[NSData alloc] initWithBytes:PyBytes_AS_STRING(object) length:(NSUInteger)PyBytes_GET_SIZE(object)];
    if (PyByteArray_Check(object))
        return [[NSData alloc] initWithBytes:PyByteArray_AS_STRING(object) length:(NSUInteger)PyByteArray_GET_SIZE(object)];
    if (PyDict_Check(object))
    {
        NSMutableDictionary *result = [[NSMutableDictionary alloc] init];
        PyObject *key = NULL;
        PyObject *value = NULL;
        Py_ssize_t position = 0;
        while (PyDict_Next(object, &position, &key, &value))
        {
            id foundationKey = OGPythonToFoundation(key);
            if (foundationKey == nil)
                continue;
            result[foundationKey] = OGPythonToFoundation(value) ?: [NSNull null];
        }
        return result;
    }
    if (PyList_Check(object) || PyTuple_Check(object))
    {
        PyObject *sequence = PySequence_Fast(object, "sequence expected");
        if (sequence == NULL)
        {
            PyErr_Clear();
            return nil;
        }
        Py_ssize_t count = PySequence_Fast_GET_SIZE(sequence);
        NSMutableArray *result = [[NSMutableArray alloc] initWithCapacity:(NSUInteger)count];
        for (Py_ssize_t index = 0; index < count; index++)
            [result addObject:OGPythonToFoundation(PySequence_Fast_GET_ITEM(sequence, index)) ?: [NSNull null]];
        Py_DECREF(sequence);
        return result;
    }
    return OGPythonForeignObject(object);
}

NSString *OGPythonTakeExceptionDescription(void)
{
    if (!PyErr_Occurred())
        return nil;
    PyObject *type = NULL;
    PyObject *value = NULL;
    PyObject *traceback = NULL;
    PyErr_Fetch(&type, &value, &traceback);
    PyErr_NormalizeException(&type, &value, &traceback);
    if (traceback != NULL && value != NULL)
        PyException_SetTraceback(value, traceback);
    NSString *description = nil;
    PyObject *module = PyImport_ImportModule("traceback");
    if (module != NULL)
    {
        PyObject *lines = PyObject_CallMethod(module, "format_exception", "OOO", type ?: Py_None, value ?: Py_None, traceback ?: Py_None);
        if (lines != NULL)
        {
            PyObject *separator = PyUnicode_FromString("");
            PyObject *joined = separator != NULL ? PyUnicode_Join(separator, lines) : NULL;
            description = OGPythonStringFromObject(joined);
            Py_XDECREF(joined);
            Py_XDECREF(separator);
            Py_DECREF(lines);
        }
        Py_DECREF(module);
    }
    if (description == nil)
        description = OGPythonStringFromObject(value) ?: @"unknown Python exception";
    PyErr_Clear();
    Py_XDECREF(type);
    Py_XDECREF(value);
    Py_XDECREF(traceback);
    return description;
}

void OGPythonReportException(NSString *context)
{
    if (!PyErr_Occurred())
        return;
    if (OGPythonHandlerObject != NULL)
    {
        PyObject *type = NULL;
        PyObject *value = NULL;
        PyObject *traceback = NULL;
        PyErr_Fetch(&type, &value, &traceback);
        PyErr_NormalizeException(&type, &value, &traceback);
        if (traceback != NULL && value != NULL)
            PyException_SetTraceback(value, traceback);
        PyObject *result = PyObject_CallMethod(OGPythonHandlerObject, "report_exception", "sO", [context UTF8String] ?: "", value ?: Py_None);
        Py_XDECREF(type);
        Py_XDECREF(value);
        Py_XDECREF(traceback);
        if (result != NULL)
        {
            Py_DECREF(result);
            return;
        }
    }
    OGPythonLog(6, @"pysdk", [NSString stringWithFormat:@"%@: %@", context, OGPythonTakeExceptionDescription()]);
}

PyObject *OGPythonCallHandler(const char *name, PyObject *arguments)
{
    if (arguments == NULL)
    {
        OGPythonReportException([NSString stringWithUTF8String:name]);
        return NULL;
    }
    if (OGPythonHandlerObject == NULL)
    {
        Py_DECREF(arguments);
        return NULL;
    }
    if (OGPythonHandlerNames == NULL)
        OGPythonHandlerNames = PyDict_New();
    if (OGPythonHandlerNames == NULL)
    {
        Py_DECREF(arguments);
        return NULL;
    }
    PyObject *methodName = PyDict_GetItemString(OGPythonHandlerNames, name);
    if (methodName == NULL)
    {
        methodName = PyUnicode_InternFromString(name);
        if (methodName == NULL)
        {
            Py_DECREF(arguments);
            return NULL;
        }
        int inserted = PyDict_SetItemString(OGPythonHandlerNames, name, methodName);
        Py_DECREF(methodName);
        if (inserted < 0)
        {
            Py_DECREF(arguments);
            return NULL;
        }
    }
    Py_ssize_t count = PyTuple_Size(arguments);
    PyObject *result = NULL;
    if (count >= 0)
    {
        PyObject *local[9];
        PyObject **values = count < 9 ? local : PyMem_Malloc(((size_t)count + 1) * sizeof(PyObject *));
        if (values != NULL)
        {
            PyObject *handler = Py_NewRef(OGPythonHandlerObject);
            Py_INCREF(methodName);
            values[0] = handler;
            for (Py_ssize_t i = 0; i < count; i++)
                values[i + 1] = PyTuple_GET_ITEM(arguments, i);
            result = PyObject_VectorcallMethod(methodName, values, (size_t)count + 1, NULL);
            Py_DECREF(methodName);
            Py_DECREF(handler);
            if (values != local)
                PyMem_Free(values);
        }
        else
            PyErr_NoMemory();
    }
    Py_DECREF(arguments);
    if (result == NULL)
        OGPythonReportException([NSString stringWithUTF8String:name]);
    return result;
}

static void OGPythonInvokeCallable(PyObject *callable)
{
    @autoreleasepool
    {
        PyGILState_STATE state = PyGILState_Ensure();
        PyObject *result = PyObject_CallNoArgs(callable);
        if (result == NULL)
            OGPythonReportException(@"queued callback");
        else
            Py_DECREF(result);
        Py_DECREF(callable);
        PyGILState_Release(state);
    }
}

static void OGPythonSchedule(dispatch_queue_t queue, PyObject *callable, double delay)
{
    Py_INCREF(callable);
    dispatch_block_t block = ^
    {
        OGPythonInvokeCallable(callable);
    };
    if (delay > 0.0)
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(delay * (double)NSEC_PER_SEC)), queue, block);
    else
        dispatch_async(queue, block);
}

@interface OGPythonQueue : NSObject
{
@public
    dispatch_queue_t _queue;
}

@end

@implementation OGPythonQueue

- (void)dealloc
{
#if !OS_OBJECT_USE_OBJC
    if (_queue != NULL)
        dispatch_release(_queue);
#endif
}

@end

static dispatch_queue_t OGPythonQueueNamed(NSString *name)
{
    pthread_mutex_lock(&OGPythonQueuesLock);
    if (OGPythonQueues == nil)
        OGPythonQueues = [[NSMutableDictionary alloc] init];
    OGPythonQueue *entry = OGPythonQueues[name];
    if (entry == nil)
    {
        entry = [[OGPythonQueue alloc] init];
        NSString *label = [@"org.onegram.plugins." stringByAppendingString:name];
        entry->_queue = dispatch_queue_create([label UTF8String], DISPATCH_QUEUE_SERIAL);
        OGPythonQueues[name] = entry;
    }
    dispatch_queue_t queue = entry->_queue;
    pthread_mutex_unlock(&OGPythonQueuesLock);
    return queue;
}

static PyObject *OGPythonModuleLog(PyObject *__unused module, PyObject *arguments)
{
    @autoreleasepool
    {
        int priority = 4;
        const char *tag = NULL;
        const char *text = NULL;
        if (!PyArg_ParseTuple(arguments, "iss", &priority, &tag, &text))
            return NULL;
        NSString *tagString = [[NSString alloc] initWithUTF8String:tag];
        NSString *textString = [[NSString alloc] initWithUTF8String:text];
        Py_BEGIN_ALLOW_THREADS
        OGPythonLog(priority, tagString, textString);
        Py_END_ALLOW_THREADS
        Py_RETURN_NONE;
    }
}

static PyObject *OGPythonModuleRunOnMain(PyObject *__unused module, PyObject *arguments)
{
    @autoreleasepool
    {
        PyObject *callable = NULL;
        double delay = 0.0;
        if (!PyArg_ParseTuple(arguments, "O|d", &callable, &delay))
            return NULL;
        if (!PyCallable_Check(callable))
        {
            PyErr_SetString(PyExc_TypeError, "callable expected");
            return NULL;
        }
        OGPythonSchedule(dispatch_get_main_queue(), callable, delay);
        Py_RETURN_NONE;
    }
}

static PyObject *OGPythonModuleRunOnQueue(PyObject *__unused module, PyObject *arguments)
{
    @autoreleasepool
    {
        const char *name = NULL;
        PyObject *callable = NULL;
        double delay = 0.0;
        if (!PyArg_ParseTuple(arguments, "sO|d", &name, &callable, &delay))
            return NULL;
        if (!PyCallable_Check(callable))
        {
            PyErr_SetString(PyExc_TypeError, "callable expected");
            return NULL;
        }
        OGPythonSchedule(OGPythonQueueNamed([[NSString alloc] initWithUTF8String:name]), callable, delay);
        Py_RETURN_NONE;
    }
}

static PyObject *OGPythonModuleIsMainThread(PyObject *__unused module, PyObject *__unused arguments)
{
    @autoreleasepool
    {
        return PyBool_FromLong([NSThread isMainThread]);
    }
}

static PyObject *OGPythonModuleSetHandler(PyObject *__unused module, PyObject *arguments)
{
    @autoreleasepool
    {
        PyObject *handler = NULL;
        if (!PyArg_ParseTuple(arguments, "O", &handler))
            return NULL;
        PyObject *previous = OGPythonHandlerObject;
        if (handler == Py_None)
            OGPythonHandlerObject = NULL;
        else
        {
            Py_INCREF(handler);
            OGPythonHandlerObject = handler;
        }
        Py_XDECREF(previous);
        Py_RETURN_NONE;
    }
}

static PyObject *OGPythonModuleSetHookFilter(PyObject *__unused module, PyObject *arguments)
{
    @autoreleasepool
    {
        int kind = 0;
        PyObject *constructors = NULL;
        if (!PyArg_ParseTuple(arguments, "iO", &kind, &constructors))
            return NULL;
        if (kind < 0 || kind >= OGPluginHookKindCount)
        {
            PyErr_SetString(PyExc_ValueError, "unknown hook kind");
            return NULL;
        }
        if (constructors == Py_None)
        {
            OGPluginHooksSetFilter((OGPluginHookKind)kind, NULL, 0);
            Py_RETURN_NONE;
        }
        PyObject *sequence = PySequence_Fast(constructors, "sequence of constructor identifiers expected");
        if (sequence == NULL)
            return NULL;
        Py_ssize_t count = PySequence_Fast_GET_SIZE(sequence);
        int32_t *values = count > 0 ? malloc(sizeof(int32_t) * (size_t)count) : NULL;
        for (Py_ssize_t index = 0; index < count; index++)
        {
            long long value = PyLong_AsLongLong(PySequence_Fast_GET_ITEM(sequence, index));
            if (value == -1 && PyErr_Occurred())
            {
                free(values);
                Py_DECREF(sequence);
                return NULL;
            }
            values[index] = (int32_t)(uint32_t)(value & 0xffffffffLL);
        }
        Py_DECREF(sequence);
        OGPluginHooksSetFilter((OGPluginHookKind)kind, values, (NSUInteger)count);
        free(values);
        Py_RETURN_NONE;
    }
}

static PyObject *OGPythonModuleSetLinkInterception(PyObject *__unused module, PyObject *arguments)
{
    @autoreleasepool
    {
        int enabled = 0;
        if (!PyArg_ParseTuple(arguments, "p", &enabled))
            return NULL;
        OGPluginHooksSetLinkInterception(enabled != 0);
        Py_RETURN_NONE;
    }
}

static NSArray *OGPythonStringArray(PyObject *object, const char *message)
{
    PyObject *sequence = PySequence_Fast(object, message);
    if (sequence == NULL)
        return nil;
    Py_ssize_t count = PySequence_Fast_GET_SIZE(sequence);
    NSMutableArray *values = [[NSMutableArray alloc] initWithCapacity:(NSUInteger)count];
    for (Py_ssize_t index = 0; index < count; index++)
    {
        PyObject *item = PySequence_Fast_GET_ITEM(sequence, index);
        const char *text = PyUnicode_Check(item) ? PyUnicode_AsUTF8(item) : NULL;
        if (text == NULL)
        {
            Py_DECREF(sequence);
            if (!PyErr_Occurred())
                PyErr_SetString(PyExc_TypeError, message);
            return nil;
        }
        [values addObject:[[NSString alloc] initWithUTF8String:text]];
    }
    Py_DECREF(sequence);
    return values;
}

static PyObject *OGPythonModuleSetDocumentExtensions(PyObject *__unused module, PyObject *arguments)
{
    @autoreleasepool
    {
        PyObject *extensions = NULL;
        if (!PyArg_ParseTuple(arguments, "O", &extensions))
            return NULL;
        NSArray *values = OGPythonStringArray(extensions, "sequence of extension strings expected");
        if (values == nil)
            return NULL;
        OGPluginHooksSetDocumentExtensions(values);
        Py_RETURN_NONE;
    }
}

static PyObject *OGPythonModuleSetMenuTypes(PyObject *__unused module, PyObject *arguments)
{
    @autoreleasepool
    {
        PyObject *types = NULL;
        if (!PyArg_ParseTuple(arguments, "O", &types))
            return NULL;
        NSArray *values = OGPythonStringArray(types, "sequence of menu type strings expected");
        if (values == nil)
            return NULL;
        OGPluginHooksSetMenuTypes(values);
        Py_RETURN_NONE;
    }
}

static OGPythonPendingRequest *OGPythonTakeRequest(NSNumber *identifier)
{
    pthread_mutex_lock(&OGPythonRequestsLock);
    OGPythonPendingRequest *request = OGPythonRequests[identifier];
    if (request != nil)
    {
        [OGPythonRequests removeObjectForKey:identifier];
        if (request->_finished)
            request = nil;
        else
            request->_finished = true;
    }
    pthread_mutex_unlock(&OGPythonRequestsLock);
    return request;
}

static PyObject *OGPythonModuleSendRequest(PyObject *__unused module, PyObject *arguments)
{
    @autoreleasepool
    {
        Py_ssize_t account = 0;
        const char *bytes = NULL;
        Py_ssize_t length = 0;
        PyObject *callback = NULL;
        int flags = 0;
        if (!PyArg_ParseTuple(arguments, "ny#O|i", &account, &bytes, &length, &callback, &flags))
            return NULL;
        if (callback != Py_None && !PyCallable_Check(callback))
        {
            PyErr_SetString(PyExc_TypeError, "callback must be callable or None");
            return NULL;
        }
        id<OGPluginHost> host = OGPluginsHost();
        if (host == nil)
        {
            PyErr_SetString(PyExc_RuntimeError, "The Telegram connection is not available");
            return NULL;
        }
        NSData *payload = [[NSData alloc] initWithBytes:bytes length:(NSUInteger)length];
        OGPythonPendingRequest *request = [[OGPythonPendingRequest alloc] init];
        Py_INCREF(callback);
        request->_callback = callback;
        pthread_mutex_lock(&OGPythonRequestsLock);
        if (OGPythonRequests == nil)
            OGPythonRequests = [[NSMutableDictionary alloc] init];
        NSNumber *identifier = @(OGPythonNextRequest++);
        OGPythonRequests[identifier] = request;
        pthread_mutex_unlock(&OGPythonRequestsLock);
        id token = nil;
        Py_BEGIN_ALLOW_THREADS
        token = [host pluginHostPerformRequest:payload account:(NSInteger)account flags:flags completion:^(NSData *response, int32_t errorCode, NSString *errorDescription)
        {
            OGPythonPendingRequest *pending = OGPythonTakeRequest(identifier);
            if (pending == nil)
                return;
            @autoreleasepool
            {
                PyGILState_STATE state = PyGILState_Ensure();
                PyObject *target = pending->_callback;
                pending->_callback = NULL;
                if (target != Py_None)
                {
                    PyObject *data = response != nil ? PyBytes_FromStringAndSize(response.bytes, (Py_ssize_t)response.length) : (Py_INCREF(Py_None), Py_None);
                    PyObject *text = errorDescription != nil ? PyUnicode_FromString([errorDescription UTF8String]) : (Py_INCREF(Py_None), Py_None);
                    PyObject *result = data != NULL && text != NULL ? PyObject_CallFunction(target, "OiO", data, (int)errorCode, text) : NULL;
                    Py_XDECREF(data);
                    Py_XDECREF(text);
                    if (result == NULL)
                        OGPythonReportException(@"request callback");
                    else
                        Py_DECREF(result);
                }
                Py_DECREF(target);
                PyGILState_Release(state);
            }
        }];
        Py_END_ALLOW_THREADS
        pthread_mutex_lock(&OGPythonRequestsLock);
        request->_token = token;
        pthread_mutex_unlock(&OGPythonRequestsLock);
        return PyLong_FromLongLong([identifier longLongValue]);
    }
}

static PyObject *OGPythonModuleCancelRequest(PyObject *__unused module, PyObject *arguments)
{
    @autoreleasepool
    {
        long long value = 0;
        if (!PyArg_ParseTuple(arguments, "L", &value))
            return NULL;
        OGPythonPendingRequest *request = OGPythonTakeRequest(@(value));
        if (request == nil)
            Py_RETURN_FALSE;
        id token = request->_token;
        PyObject *callback = request->_callback;
        request->_callback = NULL;
        Py_XDECREF(callback);
        id<OGPluginHost> host = OGPluginsHost();
        Py_BEGIN_ALLOW_THREADS
        if (token != nil)
            [host pluginHostCancelRequest:token];
        Py_END_ALLOW_THREADS
        Py_RETURN_TRUE;
    }
}

static PyObject *OGPythonModulePostNotification(PyObject *__unused module, PyObject *arguments)
{
    @autoreleasepool
    {
        const char *name = NULL;
        PyObject *payload = Py_None;
        if (!PyArg_ParseTuple(arguments, "s|O", &name, &payload))
            return NULL;
        NSString *eventName = [[NSString alloc] initWithUTF8String:name];
        id eventPayload = OGPythonToFoundation(payload);
        NSMutableDictionary *userInfo = [[NSMutableDictionary alloc] init];
        userInfo[OGPluginsEventNameKey] = eventName;
        if (eventPayload != nil)
            userInfo[OGPluginsEventPayloadKey] = eventPayload;
        dispatch_async(dispatch_get_main_queue(), ^
        {
            [[NSNotificationCenter defaultCenter] postNotificationName:OGPluginsEventNotification object:nil userInfo:userInfo];
        });
        Py_RETURN_NONE;
    }
}

static PyObject *OGPythonModuleAccounts(PyObject *__unused module, PyObject *__unused arguments)
{
    @autoreleasepool
    {
        id<OGPluginHost> host = OGPluginsHost();
        NSArray *accounts = nil;
        Py_BEGIN_ALLOW_THREADS
        accounts = host != nil ? [host pluginHostAccounts] : @[];
        Py_END_ALLOW_THREADS
        return OGPythonFromFoundation(accounts ?: @[]);
    }
}

static PyMethodDef OGPythonModuleMethods[] = {
    {"draw_pixels", OGGraphicsDrawPixels, METH_VARARGS, NULL},
    {"accounts", OGPythonModuleAccounts, METH_NOARGS, NULL},
    {"send_request", OGPythonModuleSendRequest, METH_VARARGS, NULL},
    {"cancel_request", OGPythonModuleCancelRequest, METH_VARARGS, NULL},
    {"post_notification", OGPythonModulePostNotification, METH_VARARGS, NULL},
    {"log", OGPythonModuleLog, METH_VARARGS, NULL},
    {"run_on_main", OGPythonModuleRunOnMain, METH_VARARGS, NULL},
    {"run_on_queue", OGPythonModuleRunOnQueue, METH_VARARGS, NULL},
    {"is_main_thread", OGPythonModuleIsMainThread, METH_NOARGS, NULL},
    {"set_handler", OGPythonModuleSetHandler, METH_VARARGS, NULL},
    {"set_hook_filter", OGPythonModuleSetHookFilter, METH_VARARGS, NULL},
    {"set_link_interception", OGPythonModuleSetLinkInterception, METH_VARARGS, NULL},
    {"set_document_extensions", OGPythonModuleSetDocumentExtensions, METH_VARARGS, NULL},
    {"set_menu_types", OGPythonModuleSetMenuTypes, METH_VARARGS, NULL},
    {"objc_signature", OGPythonObjCSignature, METH_VARARGS, NULL},
    {"objc_invoke", OGPythonObjCInvoke, METH_VARARGS, NULL},
    {"objc_set_exception", OGPythonObjCSetExceptionType, METH_O, NULL},
    {"set_capability_gate", OGPythonAuditSetGate, METH_O, NULL},
    {NULL, NULL, 0, NULL}
};

static struct PyModuleDef OGPythonModuleDefinition = {
    PyModuleDef_HEAD_INIT,
    "_onegram",
    NULL,
    -1,
    OGPythonModuleMethods,
    NULL,
    NULL,
    NULL,
    NULL
};

PyObject *OGPythonModuleInit(void)
{
    PyObject *module = PyModule_Create(&OGPythonModuleDefinition);
    if (module == NULL)
        return NULL;
    if (PyModule_AddIntConstant(module, "HOOK_REQUEST", OGPluginHookKindRequest) != 0 ||
        PyModule_AddIntConstant(module, "HOOK_UPDATE", OGPluginHookKindUpdate) != 0 ||
        PyModule_AddIntConstant(module, "HOOK_UPDATES", OGPluginHookKindUpdates) != 0 ||
        PyModule_AddIntConstant(module, "HOOK_SEND_MESSAGE", OGPluginHookKindSendMessage) != 0 ||
        PyModule_AddIntConstant(module, "ACTION_CONTINUE", OGPluginHookActionContinue) != 0 ||
        PyModule_AddIntConstant(module, "ACTION_CANCEL", OGPluginHookActionCancel) != 0 ||
        PyModule_AddIntConstant(module, "ACTION_REPLACE", OGPluginHookActionReplace) != 0)
    {
        Py_DECREF(module);
        return NULL;
    }
    return module;
}

#endif
