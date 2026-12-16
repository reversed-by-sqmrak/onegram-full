#import "OGPlugins.h"

#if OG_PLUGINS_AVAILABLE

#import <Foundation/Foundation.h>
#define PY_SSIZE_T_CLEAN
#include <Python.h>

FOUNDATION_EXPORT PyObject *OGPythonModuleInit(void);
FOUNDATION_EXPORT PyObject *OGPythonFromFoundation(id object);
FOUNDATION_EXPORT id OGPythonToFoundation(PyObject *object);
FOUNDATION_EXPORT NSString *OGPythonTakeExceptionDescription(void);
FOUNDATION_EXPORT void OGPythonReportException(NSString *context);
FOUNDATION_EXPORT PyObject *OGPythonCallHandler(const char *name, PyObject *arguments);
FOUNDATION_EXPORT void OGPythonLog(NSInteger priority, NSString *tag, NSString *text);
FOUNDATION_EXPORT bool OGPythonAuditInstall(void);
FOUNDATION_EXPORT PyObject *OGPythonAuditSetGate(PyObject *self, PyObject *gate);
FOUNDATION_EXPORT PyObject *OGPythonStringFromNSString(NSString *string);
FOUNDATION_EXPORT PyObject *OGPythonObjCSignature(PyObject *self, PyObject *arguments);
FOUNDATION_EXPORT PyObject *OGPythonObjCInvoke(PyObject *self, PyObject *arguments);
FOUNDATION_EXPORT PyObject *OGPythonObjCSetExceptionType(PyObject *self, PyObject *exception);

#endif
