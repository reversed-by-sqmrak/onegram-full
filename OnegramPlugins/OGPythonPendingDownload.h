#import "OGPlugins.h"

#if OG_PLUGINS_AVAILABLE

#ifndef Py_PYTHON_H
typedef struct _object PyObject;
#endif

@interface OGPythonPendingDownload : NSObject
{
@public
    PyObject *_progress;
    PyObject *_completion;
    id _token;
    long long _progressLoaded;
    long long _progressTotal;
    bool _progressScheduled;
}

@end

#endif
