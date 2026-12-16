#import "OGPythonBridge.h"

#if OG_PLUGINS_AVAILABLE

#import <objc/runtime.h>

#include <string.h>

@interface NSInvocation (OGPythonObjCPrivate)

- (void)invokeUsingIMP:(IMP)implementation;

@end

static PyObject *OGPythonObjCExceptionType = NULL;

static const char *OGPythonObjCTypeStart(const char *encoding)
{
    if (encoding == NULL)
        return "";
    while (*encoding != '\0' && memchr("rnNoORVA+j", *encoding, 11) != NULL)
        encoding++;
    return encoding;
}

static bool OGPythonObjCTypeAllowed(unsigned char code, bool result)
{
    if (code == '#' || code == '*' || code == ':' || code == '{')
        return true;
    if (result && code == 'v')
        return true;
    if (code >= 63 && code <= 84 && (0x14241bU & (1U << (code - 63))) != 0)
        return true;
    if (code >= 94 && code <= 115 && (0x284961U & (1U << (code - 94))) != 0)
        return true;
    return false;
}

static void OGPythonObjCSignatureDestroy(PyObject *capsule)
{
    void *pointer = PyCapsule_GetPointer(capsule, "onegram.objc.signature");
    if (pointer == NULL)
        return;
    NSMethodSignature *signature = (__bridge_transfer NSMethodSignature *)pointer;
    (void)signature;
}

static int OGPythonObjCSetArgument(const char *type, void *buffer, NSUInteger size, PyObject *value)
{
    unsigned char code = (unsigned char)*type;
    if (code == '{')
    {
        if (!PyObject_CheckBuffer(value))
            return 0;
        Py_buffer view;
        if (PyObject_GetBuffer(value, &view, 0) != 0)
            return -1;
        int result = 0;
        if ((NSUInteger)view.len == size)
        {
            memcpy(buffer, view.buf, size);
            result = 1;
        }
        PyBuffer_Release(&view);
        return result;
    }
    if (code == '#' || code == '*' || code == ':' || code == '^' || code == '?' || code == '@')
    {
        void *pointer = NULL;
        if (value != Py_None)
        {
            if (PyLong_Check(value))
            {
                pointer = PyLong_AsVoidPtr(value);
                if (pointer == NULL && PyErr_Occurred())
                    return -1;
            }
            else if (PyBytes_Check(value))
                pointer = PyBytes_AS_STRING(value);
            else
                return 0;
        }
        if (size < sizeof(void *))
            return 0;
        memcpy(buffer, &pointer, sizeof(pointer));
        return 1;
    }
    if (code == 'B')
    {
        if (!PyLong_Check(value))
            return 0;
        unsigned long long raw = PyLong_AsUnsignedLongLongMask(value);
        if (PyErr_Occurred())
            return -1;
        uint8_t flag = raw != 0 ? 1 : 0;
        memcpy(buffer, &flag, sizeof(flag));
        return 1;
    }
    if (code == 'C' || code == 'I' || code == 'L' || code == 'Q' || code == 'S' ||
        code == 'c' || code == 'i' || code == 'l' || code == 'q' || code == 's')
    {
        if (!PyLong_Check(value))
            return 0;
        unsigned long long raw = PyLong_AsUnsignedLongLongMask(value);
        if (PyErr_Occurred())
            return -1;
        switch (size)
        {
            case 1:
            {
                uint8_t item = (uint8_t)raw;
                memcpy(buffer, &item, sizeof(item));
                break;
            }
            case 2:
            {
                uint16_t item = (uint16_t)raw;
                memcpy(buffer, &item, sizeof(item));
                break;
            }
            case 4:
            {
                uint32_t item = (uint32_t)raw;
                memcpy(buffer, &item, sizeof(item));
                break;
            }
            case 8:
            {
                uint64_t item = (uint64_t)raw;
                memcpy(buffer, &item, sizeof(item));
                break;
            }
            default:
                return 0;
        }
        return 1;
    }
    if (code == 'd' || code == 'f')
    {
        double number = PyFloat_AsDouble(value);
        if (number == -1.0 && PyErr_Occurred())
            return -1;
        if (code == 'f')
        {
            float item = (float)number;
            memcpy(buffer, &item, sizeof(item));
        }
        else
            memcpy(buffer, &number, sizeof(number));
        return 1;
    }
    return 0;
}

static PyObject *OGPythonObjCReturnValue(const char *type, const void *buffer, NSUInteger length, PyObject *structure)
{
    unsigned char code = (unsigned char)*type;
    if (code == 'c' || code == 'i' || code == 'l' || code == 'q' || code == 's')
    {
        if (length == 4)
        {
            int32_t value = 0;
            memcpy(&value, buffer, sizeof(value));
            return PyLong_FromLong((long)value);
        }
        if (length == 2)
        {
            int16_t value = 0;
            memcpy(&value, buffer, sizeof(value));
            return PyLong_FromLong((long)value);
        }
        if (length == 1)
        {
            int8_t value = 0;
            memcpy(&value, buffer, sizeof(value));
            return PyLong_FromLong((long)value);
        }
        int64_t value = 0;
        memcpy(&value, buffer, length < sizeof(value) ? (size_t)length : sizeof(value));
        return PyLong_FromLongLong((long long)value);
    }
    if (code == 'B')
    {
        uint8_t value = 0;
        if (length != 0)
            memcpy(&value, buffer, sizeof(value));
        return PyBool_FromLong(value & 1);
    }
    if (code == 'C' || code == 'I' || code == 'L' || code == 'Q' || code == 'S')
    {
        if (length == 4)
        {
            uint32_t value = 0;
            memcpy(&value, buffer, sizeof(value));
            return PyLong_FromUnsignedLong((unsigned long)value);
        }
        if (length == 2)
        {
            uint16_t value = 0;
            memcpy(&value, buffer, sizeof(value));
            return PyLong_FromUnsignedLong((unsigned long)value);
        }
        if (length == 1)
        {
            uint8_t value = 0;
            memcpy(&value, buffer, sizeof(value));
            return PyLong_FromUnsignedLong((unsigned long)value);
        }
        uint64_t value = 0;
        memcpy(&value, buffer, length < sizeof(value) ? (size_t)length : sizeof(value));
        return PyLong_FromUnsignedLongLong((unsigned long long)value);
    }
    if (code == 'd' || code == 'f')
    {
        if (code == 'f')
        {
            float value = 0.0f;
            if (length != 0)
                memcpy(&value, buffer, sizeof(value));
            return PyFloat_FromDouble((double)value);
        }
        double value = 0.0;
        if (length != 0)
            memcpy(&value, buffer, sizeof(value));
        return PyFloat_FromDouble(value);
    }
    if (code == 'v')
        Py_RETURN_NONE;
    if (code == '{')
    {
        if (structure == NULL || structure == Py_None)
        {
            PyErr_SetString(PyExc_TypeError, "a writable structure is required for the result");
            return NULL;
        }
        Py_buffer view;
        if (PyObject_GetBuffer(structure, &view, PyBUF_WRITABLE) != 0)
        {
            if (!PyErr_Occurred())
                PyErr_SetString(PyExc_TypeError, "a writable structure is required for the result");
            return NULL;
        }
        if ((NSUInteger)view.len != length)
        {
            PyBuffer_Release(&view);
            PyErr_SetString(PyExc_ValueError, "result structure size does not match the method signature");
            return NULL;
        }
        memcpy(view.buf, buffer, length);
        PyBuffer_Release(&view);
        Py_RETURN_NONE;
    }
    if (code == '*')
    {
        const char *text = NULL;
        if (length >= sizeof(char *))
            memcpy(&text, buffer, sizeof(text));
        if (text == NULL)
            Py_RETURN_NONE;
        return PyBytes_FromString(text);
    }
    void *pointer = NULL;
    if (length >= sizeof(void *))
        memcpy(&pointer, buffer, sizeof(pointer));
    if (pointer == NULL)
        Py_RETURN_NONE;
    return PyLong_FromVoidPtr(pointer);
}

PyObject *OGPythonObjCSignature(PyObject *self, PyObject *arguments)
{
    (void)self;
    const char *types = NULL;
    if (!PyArg_ParseTuple(arguments, "y", &types))
        return NULL;
    NSMethodSignature *signature = [NSMethodSignature signatureWithObjCTypes:types];
    if (signature == nil || [signature numberOfArguments] < 2)
        Py_RETURN_NONE;
    const char *returnType = OGPythonObjCTypeStart([signature methodReturnType]);
    if (!OGPythonObjCTypeAllowed((unsigned char)*returnType, true))
        Py_RETURN_NONE;
    NSUInteger argumentCount = [signature numberOfArguments];
    for (NSUInteger index = 2; index < argumentCount; index++)
    {
        const char *argumentType = OGPythonObjCTypeStart([signature getArgumentTypeAtIndex:index]);
        if (!OGPythonObjCTypeAllowed((unsigned char)*argumentType, false))
            Py_RETURN_NONE;
    }
    void *pointer = (__bridge_retained void *)signature;
    PyObject *capsule = PyCapsule_New(pointer, "onegram.objc.signature", OGPythonObjCSignatureDestroy);
    if (capsule == NULL)
    {
        NSMethodSignature *released = (__bridge_transfer NSMethodSignature *)pointer;
        (void)released;
        return NULL;
    }
    return capsule;
}

PyObject *OGPythonObjCSetExceptionType(PyObject *self, PyObject *exception)
{
    (void)self;
    if (!PyExceptionClass_Check(exception))
    {
        PyErr_SetString(PyExc_TypeError, "an exception class is required");
        return NULL;
    }
    Py_INCREF(exception);
    PyObject *previous = OGPythonObjCExceptionType;
    OGPythonObjCExceptionType = exception;
    Py_XDECREF(previous);
    Py_RETURN_NONE;
}

PyObject *OGPythonObjCInvoke(PyObject *self, PyObject *arguments)
{
    (void)self;
    PyObject *capsule = NULL;
    PyObject *targetObject = NULL;
    PyObject *selectorObject = NULL;
    PyObject *values = NULL;
    PyObject *structure = Py_None;
    PyObject *superclassObject = Py_None;
    if (!PyArg_ParseTuple(arguments, "OOOO!|OO", &capsule, &targetObject, &selectorObject, &PyTuple_Type, &values, &structure, &superclassObject))
        return NULL;
    void *signaturePointer = PyCapsule_GetPointer(capsule, "onegram.objc.signature");
    if (signaturePointer == NULL)
        return NULL;
    NSMethodSignature *signature = (__bridge NSMethodSignature *)signaturePointer;
    void *target = PyLong_AsVoidPtr(targetObject);
    if (target == NULL)
    {
        if (PyErr_Occurred())
            return NULL;
        PyErr_SetString(PyExc_ValueError, "a message cannot be sent to nil through the guarded path");
        return NULL;
    }
    SEL name = (SEL)PyLong_AsVoidPtr(selectorObject);
    if (name == NULL)
    {
        if (PyErr_Occurred())
            return NULL;
        PyErr_SetString(PyExc_ValueError, "a selector is required");
        return NULL;
    }
    IMP implementation = NULL;
    if (superclassObject != Py_None)
    {
        Class superclass = (__bridge Class)PyLong_AsVoidPtr(superclassObject);
        if (superclass == NULL)
        {
            if (PyErr_Occurred())
                return NULL;
            PyErr_SetString(PyExc_ValueError, "a superclass is required for a super message");
            return NULL;
        }
        Method method = class_getInstanceMethod(superclass, name);
        if (method == NULL || ![NSInvocation instancesRespondToSelector:@selector(invokeUsingIMP:)])
            Py_RETURN_NOTIMPLEMENTED;
        implementation = method_getImplementation(method);
    }
    NSUInteger argumentCount = [signature numberOfArguments];
    if (argumentCount != (NSUInteger)(PyTuple_GET_SIZE(values) + 2))
    {
        PyErr_SetString(PyExc_TypeError, "argument count does not match the method signature");
        return NULL;
    }
    NSInvocation *invocation = [NSInvocation invocationWithMethodSignature:signature];
    [invocation setArgument:&target atIndex:0];
    [invocation setArgument:&name atIndex:1];
    for (NSUInteger index = 2; index < argumentCount; index++)
    {
        const char *argumentType = OGPythonObjCTypeStart([signature getArgumentTypeAtIndex:index]);
        NSUInteger size = 0;
        NSGetSizeAndAlignment(argumentType, &size, NULL);
        uint8_t local[128];
        void *buffer = local;
        if (size > sizeof(local))
        {
            buffer = PyMem_Malloc(size);
            if (buffer == NULL)
                return PyErr_NoMemory();
        }
        memset(buffer, 0, size);
        PyObject *value = PyTuple_GET_ITEM(values, (Py_ssize_t)index - 2);
        int status = OGPythonObjCSetArgument(argumentType, buffer, size, value);
        if (status == 1)
            [invocation setArgument:buffer atIndex:index];
        if (buffer != local)
            PyMem_Free(buffer);
        if (status < 0)
            return NULL;
        if (status == 0)
            Py_RETURN_NOTIMPLEMENTED;
    }
    PyThreadState *threadState = PyEval_SaveThread();
    if (implementation != NULL)
        [invocation invokeUsingIMP:implementation];
    else
        [invocation invoke];
    PyEval_RestoreThread(threadState);
    const char *returnType = OGPythonObjCTypeStart([signature methodReturnType]);
    NSUInteger returnLength = [signature methodReturnLength];
    if (returnLength == 0)
        Py_RETURN_NONE;
    uint8_t local[128];
    void *buffer = local;
    if (returnLength > sizeof(local))
    {
        buffer = PyMem_Malloc(returnLength);
        if (buffer == NULL)
            return PyErr_NoMemory();
    }
    memset(buffer, 0, returnLength);
    [invocation getReturnValue:buffer];
    PyObject *result = OGPythonObjCReturnValue(returnType, buffer, returnLength, structure);
    if (buffer != local)
        PyMem_Free(buffer);
    return result;
}

#endif
