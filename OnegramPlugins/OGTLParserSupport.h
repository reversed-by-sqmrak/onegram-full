#import "OGPlugins.h"

#if OG_PLUGINS_AVAILABLE

#ifndef OG_TL_PARSER_SUPPORT_H
#define OG_TL_PARSER_SUPPORT_H

#import "TLMetaClassStore.h"

static inline id OGTLPluginReadObject(NSInputStream *is, id<TLSerializationEnvironment> environment, NSError **error)
{
    int32_t signature = [is readInt32];
    return TLMetaClassStore::constructObject(is, signature, environment, nil, error);
}

static inline NSArray *OGTLPluginReadObjectVector(NSInputStream *is, id<TLSerializationEnvironment> environment, NSError **error)
{
    int32_t marker = [is readInt32];
    int32_t count = 0;
    if (marker == TL_UNIVERSAL_VECTOR_CONSTRUCTOR)
    {
        count = [is readInt32];
    }
    else if ((uint32_t)marker <= 0x2710)
    {
        count = marker;
    }
    else
    {
        NSError *ignoredError = nil;
        (void)TLMetaClassStore::constructObject(is, marker, environment, nil, &ignoredError);
        if (error != NULL)
            *error = nil;
        return @[];
    }

    if (count < 1)
        return @[];
    if (count > 100000)
    {
        if (error != NULL)
            *error = [NSError errorWithDomain:@"TL" code:-1 userInfo:@{NSLocalizedDescriptionKey: [NSString stringWithFormat:@"Vector count %d is too large", count]}];
        return @[];
    }

    NSMutableArray *result = [[NSMutableArray alloc] initWithCapacity:(NSUInteger)count];
    for (int32_t i = 0; i < count; i++)
    {
        int32_t itemSignature = 0;
        bool failed = false;
        @autoreleasepool
        {
            NSError *itemError = nil;
            itemSignature = [is readInt32];
            id object = TLMetaClassStore::constructObject(is, itemSignature, environment, nil, &itemError);
            if (object != nil)
                [result addObject:object];
            failed = itemError != nil;
        }
        if (failed)
        {
            if (error != NULL)
                *error = [NSError errorWithDomain:@"TL" code:-1 userInfo:@{NSLocalizedDescriptionKey: [NSString stringWithFormat:@"Vector item %d/%d with signature %08x could not be parsed", i, count, itemSignature]}];
            break;
        }
    }
    return result;
}

static inline NSArray *OGTLPluginReadIntegerVector(NSInputStream *is, BOOL wide)
{
    int32_t marker = [is readInt32];
    int32_t count = 0;
    if (marker == TL_UNIVERSAL_VECTOR_CONSTRUCTOR)
        count = [is readInt32];
    else if ((uint32_t)marker <= 0x2710)
        count = marker;
    else
        return @[];

    if (count < 1 || count > 100000)
        return @[];
    NSMutableArray *result = [[NSMutableArray alloc] initWithCapacity:(NSUInteger)count];
    for (int32_t i = 0; i < count; i++)
    {
        if (wide)
            [result addObject:[NSNumber numberWithLongLong:[is readInt64]]];
        else
            [result addObject:[NSNumber numberWithInt:[is readInt32]]];
    }
    return result;
}

#endif

#endif
