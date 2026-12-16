#import "OGPlugins.h"

#if OG_PLUGINS_AVAILABLE

#import <Foundation/Foundation.h>

@interface OGYAMLParser : NSObject

- (instancetype)initWithString:(NSString *)string;
- (void)dealloc;
- (id)valueFromText:(NSString *)text indent:(unsigned int)indent;
- (id)parseNodeAtIndent:(unsigned int)indent;
- (id)parseNestedAfterIndent:(unsigned int)indent allowSequenceAtSameIndent:(BOOL)allowSequenceAtSameIndent;
- (id)parseSequenceAtIndent:(unsigned int)indent;
- (id)parseMappingAtIndent:(unsigned int)indent;
- (id)parseDocument;

@end

#endif
