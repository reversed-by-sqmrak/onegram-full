#import "OGPythonRuntime.h"

#if OG_PLUGINS_AVAILABLE

#import <UIKit/UIKit.h>

#import "OGPythonBridge.h"
#import "OGGraphicsPipeline.h"
#import "OGDexRuntime.h"
#import "../OnegramRuntime/OGCPUProfiler.h"
#import "../OnegramRuntime/OGDiagnosticsLogging.h"
#import "../OnegramRuntime/OGCrashSections.h"
#include "onegram_frozen.h"

#include <fcntl.h>
#include <unistd.h>

NSString *const OGPythonRuntimeErrorDomain = @"OGPythonRuntimeErrorDomain";

static volatile int OGPythonRuntimeRunningFlag = 0;
static volatile int32_t OGPythonRuntimeQueuedBlocks = 0;
static volatile int32_t OGPythonRuntimeAllocatedBlocks = 0;
static volatile int OGPythonRuntimeMainDepth = 0;
static NSMutableDictionary *OGPythonRuntimeKindTimings = nil;
static double OGPythonRuntimeAllocationTime = 0.0;
static double OGPythonRuntimeMainWaitTotal = 0.0;
static double OGPythonRuntimeMainStartTime = 0.0;
static double OGPythonRuntimeMainTotal = 0.0;
static double OGPythonRuntimeMainPeak = 0.0;
static NSString *OGPythonRuntimeCurrentKind = nil;

extern bool OGPythonAuditInstall(void);
extern PyInterpreterState *PyInterpreterState_Main(void);
extern const char *_Py_DumpTracebackThreads(int fd, PyInterpreterState *interp, PyThreadState *current_tstate);
extern Py_ssize_t _Py_GetAllocatedBlocks(void);

bool OGPythonRuntimeIsRunning(void)
{
    __sync_synchronize();
    return OGPythonRuntimeRunningFlag != 0;
}

bool OGPythonRuntimeHasQueuedWork(void)
{
    __sync_synchronize();
    return OGPythonRuntimeQueuedBlocks != 0;
}

void OGPythonRuntimeWorkBegin(void)
{
    __sync_fetch_and_add(&OGPythonRuntimeQueuedBlocks, 1);
}

void OGPythonRuntimeWorkEnd(void)
{
    __sync_fetch_and_sub(&OGPythonRuntimeQueuedBlocks, 1);
}

int OGPythonRuntimeEnterKind(const char *kind)
{
    if (![NSThread isMainThread])
        return (int)PyGILState_Ensure();
    double start = CFAbsoluteTimeGetCurrent();
    int depth = OGPythonRuntimeMainDepth++;
    if (depth == 0)
        OGPythonRuntimeCurrentKind = kind != NULL ? [[NSString alloc] initWithUTF8String:kind] : @"unknown";
    PyGILState_STATE state = PyGILState_Ensure();
    double after = CFAbsoluteTimeGetCurrent();
    double wait = (after - start) * 1000.0;
    if (wait > 0.0)
        OGPythonRuntimeMainWaitTotal += wait;
    if (OGPythonRuntimeMainDepth == 1)
        OGPythonRuntimeMainStartTime = after;
    return (int)state;
}

int OGPythonRuntimeEnter(void)
{
    return OGPythonRuntimeEnterKind("other");
}

void OGPythonRuntimeLeave(int state)
{
    double now = CFAbsoluteTimeGetCurrent();
    if (now - OGPythonRuntimeAllocationTime >= 5.0)
    {
        OGPythonRuntimeAllocationTime = now;
        OGPythonRuntimeAllocatedBlocks = (int32_t)_Py_GetAllocatedBlocks();
    }
    PyGILState_Release((PyGILState_STATE)state);
    if (![NSThread isMainThread] || OGPythonRuntimeMainDepth == 0)
        return;
    OGPythonRuntimeMainDepth--;
    if (OGPythonRuntimeMainDepth != 0)
        return;
    double elapsed = (CFAbsoluteTimeGetCurrent() - OGPythonRuntimeMainStartTime) * 1000.0;
    OGPythonRuntimeMainTotal += elapsed;
    if (elapsed > OGPythonRuntimeMainPeak)
        OGPythonRuntimeMainPeak = elapsed;
    NSString *kind = OGPythonRuntimeCurrentKind != nil ? OGPythonRuntimeCurrentKind : @"other";
    if (OGPythonRuntimeKindTimings == nil)
        OGPythonRuntimeKindTimings = [[NSMutableDictionary alloc] init];
    NSNumber *previous = OGPythonRuntimeKindTimings[kind];
    OGPythonRuntimeKindTimings[kind] = @(elapsed + (previous != nil ? [previous doubleValue] : 0.0));
    OGPythonRuntimeCurrentKind = nil;
}

void OGPythonRuntimeLogThreadStacks(NSString *reason)
{
    if (!OGPythonRuntimeIsRunning())
        return;
    NSString *directory = NSTemporaryDirectory();
    NSString *name = [NSString stringWithFormat:@"python-stacks-%u.txt", arc4random()];
    NSString *path = [directory stringByAppendingPathComponent:name];
    int fd = open([path fileSystemRepresentation], O_RDWR | O_CREAT | O_TRUNC, 0600);
    if (fd < 0)
        return;
    PyInterpreterState *interpreter = PyInterpreterState_Main();
    _Py_DumpTracebackThreads(fd, interpreter, NULL);
    close(fd);
    NSString *contents = [[NSString alloc] initWithContentsOfFile:path encoding:NSUTF8StringEncoding error:NULL];
    [[NSFileManager defaultManager] removeItemAtPath:path error:NULL];
    if (OGDiagnosticsActive)
    {
        NSLog(@"PYHANG begin reason=%@", reason ?: @"");
        for (NSString *line in [contents componentsSeparatedByString:@"\n"])
        {
            if (line.length != 0)
                NSLog(@"PYHANG %@", line);
        }
        NSLog(@"PYHANG end");
    }
}

static NSError *OGPythonRuntimeError(NSString *description)
{
    return [NSError errorWithDomain:OGPythonRuntimeErrorDomain code:1 userInfo:@{NSLocalizedDescriptionKey: description ?: @"Python runtime failure"}];
}

static NSError *OGPythonRuntimeStatusError(PyStatus status)
{
    NSString *function = status.func != NULL ? [[NSString alloc] initWithUTF8String:status.func] : nil;
    NSString *message = status.err_msg != NULL ? [[NSString alloc] initWithUTF8String:status.err_msg] : @"initialization failed";
    return OGPythonRuntimeError(function != nil ? [NSString stringWithFormat:@"%@: %@", function, message] : message);
}

static id OGPythonRuntimeFirstObject(NSArray *array)
{
    return array.count != 0 ? [array objectAtIndex:0] : nil;
}

static NSString *OGPythonRuntimeArchitecture(void)
{
#if defined(__arm64__)
    return @"arm64";
#else
    return @"armv7";
#endif
}

static uint64_t OGPythonRuntimePythonMemory(void)
{
    __sync_synchronize();
    return (uint64_t)(uint32_t)OGPythonRuntimeAllocatedBlocks << 6;
}

static uint64_t OGPythonRuntimeQueuedBlockCount(void)
{
    __sync_synchronize();
    return (uint64_t)(uint32_t)OGPythonRuntimeQueuedBlocks;
}

static void OGPythonRuntimePythonThreadWriter(int fd)
{
    _Py_DumpTracebackThreads(fd, NULL, NULL);
}

@interface OGPythonRuntime ()
{
    dispatch_queue_t _queue;
    dispatch_queue_t _interactiveQueue;
    NSMutableArray *_completions;
    bool _starting;
    bool _preinitializationAttempted;
    bool _frozenRegistered;
    bool _auditInstalled;
    uint32_t _registeredModules;
    bool _interpreterInitialized;
    bool _threadStateSaved;
    bool _permanentFailure;
    NSError *_startupError;
    NSString *_dataPath;
}

@end

@implementation OGPythonRuntime

+ (OGPythonRuntime *)sharedRuntime
{
    static OGPythonRuntime *runtime = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^
    {
        runtime = [[OGPythonRuntime alloc] init];
    });
    return runtime;
}

- (instancetype)init
{
    self = [super init];
    if (self != nil)
    {
        _queue = dispatch_queue_create("org.onegram.python", NULL);
        _interactiveQueue = dispatch_queue_create("org.onegram.python.interactive", NULL);
        _completions = [[NSMutableArray alloc] init];
        NSString *library = OGPythonRuntimeFirstObject(NSSearchPathForDirectoriesInDomains(NSLibraryDirectory, NSUserDomainMask, true));
        _dataPath = [library stringByAppendingPathComponent:@"OnegramPlugins"];
        OGCPUProfilerRegisterMemoryCounter(@"python", ^uint64_t
        {
            return OGPythonRuntimePythonMemory();
        });
        OGCPUProfilerRegisterMemoryCounter(@"count.python_blocks", ^uint64_t
        {
            return OGPythonRuntimeQueuedBlockCount();
        });
    }
    return self;
}

- (bool)running
{
    return OGPythonRuntimeIsRunning();
}

- (void)startWithCompletion:(void (^)(NSError *error))completion
{
    bool launch = false;
    NSError *finishedError = nil;
    bool finished = false;
    @synchronized (self)
    {
        if (OGPythonRuntimeIsRunning() || (!self->_starting && self->_permanentFailure))
        {
            finished = true;
            finishedError = self->_startupError;
        }
        else
        {
            if (completion != nil)
                [self->_completions addObject:[completion copy]];
            if (!self->_starting)
            {
                self->_starting = true;
                launch = true;
            }
        }
    }
    if (finished)
    {
        if (completion != nil)
        {
            dispatch_async(dispatch_get_main_queue(), ^
            {
                completion(finishedError);
            });
        }
        return;
    }
    if (!launch)
        return;
    OGDiagnosticsTimingBeginOnce("python_start");
    OGDiagnosticsTimingBeginOnce("plugins_load");
    NSDictionary *configuration = [self configuration];
    dispatch_async(_queue, ^
    {
        bool permanentFailure = false;
        NSError *error = [self launchWithConfiguration:configuration permanentFailure:&permanentFailure];
        OGDiagnosticsTimingEnd("python_start");
        if (error != nil)
            OGDiagnosticsTimingEnd("plugins_load");
        NSArray *completions = nil;
        @synchronized (self)
        {
            self->_startupError = error;
            self->_permanentFailure = permanentFailure;
            self->_starting = false;
            completions = [self->_completions copy];
            [self->_completions removeAllObjects];
        }
        dispatch_async(dispatch_get_main_queue(), ^
        {
            for (void (^item)(NSError *) in completions)
                item(error);
        });
    });
}

- (void)performBlock:(void (^)(void))block
{
    [self performBlock:block onQueue:_queue];
}

- (void)performInteractiveBlock:(void (^)(void))block
{
    [self performBlock:block onQueue:_interactiveQueue];
}

- (void)performBlock:(void (^)(void))block onQueue:(dispatch_queue_t)queue
{
    if (block == nil)
        return;
    void (^copy)(void) = [block copy];
    OGPythonRuntimeWorkBegin();
    dispatch_async(queue, ^
    {
        @autoreleasepool
        {
            if (OGPythonRuntimeIsRunning())
            {
                int state = OGPythonRuntimeEnterKind("other");
                copy();
                OGPythonRuntimeLeave(state);
            }
        }
        OGPythonRuntimeWorkEnd();
    });
}

- (NSDictionary *)configuration
{
    NSBundle *bundle = [NSBundle mainBundle];
    NSString *home = [[bundle bundlePath] stringByAppendingPathComponent:@"Python"];
    NSString *caches = [OGPythonRuntimeFirstObject(NSSearchPathForDirectoriesInDomains(NSCachesDirectory, NSUserDomainMask, true)) stringByAppendingPathComponent:@"OnegramPlugins"];
    NSString *documents = OGPythonRuntimeFirstObject(NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, true));
    UIDevice *device = [UIDevice currentDevice];
    NSMutableDictionary *configuration = [[NSMutableDictionary alloc] init];
    configuration[@"home"] = home;
    configuration[@"resources"] = [bundle resourcePath] ?: [bundle bundlePath];
    configuration[@"stdlib"] = [home stringByAppendingPathComponent:@"python311.zip"];
    configuration[@"runtime"] = [home stringByAppendingPathComponent:@"onegram.zip"];
    configuration[@"packages"] = [home stringByAppendingPathComponent:@"packages.zip"];
    configuration[@"data"] = _dataPath;
    configuration[@"plugins"] = [_dataPath stringByAppendingPathComponent:@"plugins"];
    configuration[@"settings"] = [_dataPath stringByAppendingPathComponent:@"settings"];
    configuration[@"site_packages"] = [_dataPath stringByAppendingPathComponent:@"site-packages"];
    configuration[@"files"] = [_dataPath stringByAppendingPathComponent:@"files"];
    configuration[@"logs"] = [_dataPath stringByAppendingPathComponent:@"logs"];
    configuration[@"bytecode"] = [_dataPath stringByAppendingPathComponent:@"bytecode"];
    configuration[@"cache"] = caches;
    configuration[@"documents"] = documents ?: _dataPath;
    configuration[@"app_version"] = [bundle objectForInfoDictionaryKey:@"CFBundleShortVersionString"] ?: @"";
    configuration[@"app_build"] = [bundle objectForInfoDictionaryKey:@"CFBundleVersion"] ?: @"";
    configuration[@"bundle_identifier"] = [bundle bundleIdentifier] ?: @"";
    configuration[@"language"] = OGPythonRuntimeFirstObject([NSLocale preferredLanguages]) ?: @"en";
    configuration[@"system_version"] = [device systemVersion] ?: @"";
    configuration[@"device_model"] = [device model] ?: @"";
    configuration[@"architecture"] = OGPythonRuntimeArchitecture();
    return configuration;
}

- (NSError *)prepareDirectories:(NSDictionary *)configuration
{
    NSFileManager *fileManager = [[NSFileManager alloc] init];
    for (NSString *key in @[@"data", @"plugins", @"settings", @"site_packages", @"files", @"logs", @"bytecode", @"cache"])
    {
        __autoreleasing NSError *error = nil;
        if (![fileManager createDirectoryAtPath:configuration[key] withIntermediateDirectories:true attributes:nil error:&error])
            return error;
    }
    if (&NSURLIsExcludedFromBackupKey != NULL)
    {
        NSURL *url = [NSURL fileURLWithPath:configuration[@"bytecode"] isDirectory:true];
        [url setResourceValue:@1 forKey:NSURLIsExcludedFromBackupKey error:NULL];
    }
    for (NSString *key in @[@"stdlib", @"runtime", @"packages"])
    {
        if (![fileManager fileExistsAtPath:configuration[key]])
            return OGPythonRuntimeError([@"Missing Python archive: " stringByAppendingString:configuration[key]]);
    }
    return nil;
}

- (NSError *)launchWithConfiguration:(NSDictionary *)configuration permanentFailure:(bool *)permanentFailure
{
    if (permanentFailure != NULL)
        *permanentFailure = false;
    if (!self->_interpreterInitialized)
    {
        NSError *directoryError = [self prepareDirectories:configuration];
        if (directoryError != nil)
            return directoryError;
        if (!self->_preinitializationAttempted)
        {
            self->_preinitializationAttempted = true;
            PyPreConfig preconfig;
            PyPreConfig_InitIsolatedConfig(&preconfig);
            preconfig.utf8_mode = 1;
            PyStatus status = Py_PreInitialize(&preconfig);
            if (PyStatus_Exception(status))
            {
                if (permanentFailure != NULL)
                    *permanentFailure = true;
                return OGPythonRuntimeStatusError(status);
            }
        }
        PyConfig config;
        PyConfig_InitIsolatedConfig(&config);
        config.install_signal_handlers = 0;
        config.site_import = 0;
        config.user_site_directory = 0;
        config.buffered_stdio = 0;
        config.parse_argv = 0;
        config.write_bytecode = 1;
        NSArray *values = @[@"Onegram", configuration[@"home"], configuration[@"home"], configuration[@"home"], configuration[@"home"], configuration[@"home"], configuration[@"bytecode"]];
        wchar_t **fields[] = {&config.program_name, &config.home, &config.prefix, &config.exec_prefix, &config.base_prefix, &config.base_exec_prefix, &config.pycache_prefix};
        for (NSUInteger index = 0; index < values.count; index++)
        {
            PyStatus status = PyConfig_SetBytesString(&config, fields[index], [[values objectAtIndex:index] fileSystemRepresentation]);
            if (PyStatus_Exception(status))
            {
                PyConfig_Clear(&config);
                return OGPythonRuntimeStatusError(status);
            }
        }
        config.module_search_paths_set = 1;
        for (NSString *path in @[configuration[@"stdlib"], configuration[@"runtime"], configuration[@"site_packages"], configuration[@"packages"]])
        {
            wchar_t *wide = Py_DecodeLocale([path fileSystemRepresentation], NULL);
            if (wide == NULL)
            {
                PyConfig_Clear(&config);
                return OGPythonRuntimeError([@"Unable to decode path " stringByAppendingString:path]);
            }
            PyStatus status = PyWideStringList_Append(&config.module_search_paths, wide);
            PyMem_RawFree(wide);
            if (PyStatus_Exception(status))
            {
                PyConfig_Clear(&config);
                return OGPythonRuntimeStatusError(status);
            }
        }
        if (!self->_frozenRegistered)
        {
            PyImport_FrozenModules = OnegramFrozenModules;
            self->_frozenRegistered = true;
        }
        if (!self->_auditInstalled)
        {
            if (!OGPythonAuditInstall())
            {
                PyConfig_Clear(&config);
                return OGPythonRuntimeError(@"Unable to install the capability audit hook");
            }
            self->_auditInstalled = true;
        }
        if (self->_registeredModules == 0)
        {
            if (PyImport_AppendInittab("_onegram", OGPythonModuleInit) != 0)
            {
                PyConfig_Clear(&config);
                return OGPythonRuntimeError(@"Unable to register the _onegram module");
            }
            self->_registeredModules = 1;
        }
        if (self->_registeredModules == 1)
        {
            if (PyImport_AppendInittab("_onegram_graphics", OGGraphicsModuleInit) != 0)
            {
                PyConfig_Clear(&config);
                return OGPythonRuntimeError(@"Unable to register the _onegram_graphics module");
            }
            self->_registeredModules = 2;
        }
        if (self->_registeredModules == 2)
        {
            if (PyImport_AppendInittab("_onegram_dex", OGDexModuleInit) != 0)
            {
                PyConfig_Clear(&config);
                return OGPythonRuntimeError(@"Unable to register the _onegram_dex module");
            }
            self->_registeredModules = 3;
        }
        PyStatus status = Py_InitializeFromConfig(&config);
        PyConfig_Clear(&config);
        if (PyStatus_Exception(status))
        {
            if (permanentFailure != NULL)
                *permanentFailure = true;
            return OGPythonRuntimeStatusError(status);
        }
        self->_interpreterInitialized = true;
        OGCrashSectionsSetPythonWriter(OGPythonRuntimePythonThreadWriter);
    }
    PyGILState_STATE gilState = PyGILState_LOCKED;
    if (self->_threadStateSaved)
        gilState = PyGILState_Ensure();
    NSError *error = nil;
    PyObject *module = PyImport_ImportModule("onegram.runtime");
    PyObject *result = NULL;
    if (module != NULL)
    {
        PyObject *settings = OGPythonFromFoundation(configuration);
        if (settings != NULL)
        {
            result = PyObject_CallMethod(module, "start", "O", settings);
            Py_DECREF(settings);
        }
        Py_DECREF(module);
    }
    if (result == NULL)
        error = OGPythonRuntimeError(OGPythonTakeExceptionDescription());
    Py_XDECREF(result);
    if (self->_threadStateSaved)
        PyGILState_Release(gilState);
    else
    {
        PyEval_SaveThread();
        self->_threadStateSaved = true;
    }
    if (error == nil)
    {
        __sync_synchronize();
        OGPythonRuntimeRunningFlag = 1;
        __sync_synchronize();
    }
    return error;
}

@end

#endif
