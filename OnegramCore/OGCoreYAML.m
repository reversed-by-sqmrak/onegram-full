#import "OGCoreYAML.h"

id OGCoreYAMLObjectWithString(id string)
{
    Class parserClass;
    id parser;
    id document;
    id result;

    if (![string isKindOfClass:[NSString class]])
        return nil;
    parserClass = NSClassFromString(@"OGYAMLParser");
    if (parserClass == nil)
        return nil;
    parser = [[parserClass alloc] performSelector:@selector(initWithString:) withObject:string];
    document = [parser performSelector:@selector(parseDocument)];
    result = [document retain];
    [parser release];
    return [result autorelease];
}
