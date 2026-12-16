#import "OGYAMLParser.h"

#if OG_PLUGINS_AVAILABLE

#import <CoreFoundation/CoreFoundation.h>

typedef struct
{
    uint32_t indent;
    __unsafe_unretained NSString *text;
} OGYAMLLine;

@implementation OGYAMLParser
{
    OGYAMLLine *_lines;
    unsigned int _count;
    unsigned int _index;
}

- (instancetype)initWithString:(NSString *)string
{
    self = [super init];
    if (self != nil)
    {
        NSCharacterSet *newlines = [NSCharacterSet newlineCharacterSet];
        NSArray *components = [string componentsSeparatedByCharactersInSet:newlines];
        NSUInteger allocationCount = components.count != 0 ? components.count : 1;
        _lines = calloc(allocationCount, sizeof(OGYAMLLine));

        for (NSString *component in components)
        {
            NSUInteger firstNonSpace = 0;
            NSUInteger componentLength = component.length;
            while (firstNonSpace < componentLength && [component characterAtIndex:firstNonSpace] == ' ')
                firstNonSpace++;

            NSString *line = [component substringFromIndex:firstNonSpace];
            NSUInteger lineLength = line.length;
            if (lineLength != 0)
            {
                NSUInteger cut = lineLength;
                BOOL hasComment = NO;
                unichar quote = 0;
                NSUInteger cursor = 0;
                while (cursor < lineLength)
                {
                    unichar character = [line characterAtIndex:cursor];
                    if (quote != 0)
                    {
                        if (character == '\\' && quote == '"')
                        {
                            cursor += 2;
                            continue;
                        }
                        if (character == quote)
                            quote = 0;
                        cursor++;
                        continue;
                    }

                    if (character == '"' || character == '\'')
                    {
                        if (cursor != 0)
                        {
                            unichar previous = [line characterAtIndex:cursor - 1];
                            quote = (previous == ' ' || previous == '\t' || previous == '{' || previous == '[' || previous == ',' || previous == ':') ? character : 0;
                        }
                        else
                        {
                            quote = character;
                        }
                    }
                    else if (character == '#')
                    {
                        if (cursor == 0)
                        {
                            cut = 0;
                            hasComment = true;
                            break;
                        }
                        unichar previous = [line characterAtIndex:cursor - 1];
                        if (previous == ' ' || previous == '\t')
                        {
                            cut = cursor;
                            hasComment = true;
                            break;
                        }
                    }
                    cursor++;
                }
                if (hasComment)
                    line = [line substringToIndex:cut];
            }

            NSString *trimmed = [line stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
            if (trimmed.length != 0 && ![trimmed isEqualToString:@"---"] && ![trimmed hasPrefix:@"%"])
            {
                _lines[_count].indent = (uint32_t)firstNonSpace;
                _lines[_count].text = (__bridge NSString *)CFRetain((__bridge CFTypeRef)trimmed);
                _count++;
            }
        }
    }
    return self;
}

- (void)dealloc
{
    if (_lines != NULL)
    {
        for (unsigned int i = 0; i < _count; i++)
        {
            if (_lines[i].text != nil)
                CFRelease((__bridge CFTypeRef)_lines[i].text);
        }
        free(_lines);
        _lines = NULL;
    }
}

static NSUInteger OGYAMLFindMappingColon(NSString *text)
{
    NSUInteger length = text.length;
    if (length == 0)
        return NSNotFound;

    unichar first = [text characterAtIndex:0];
    if ((first | 0x20) == '{')
        return NSNotFound;

    NSUInteger start = 0;
    if (first == '"' || first == '\'')
    {
        NSUInteger cursor = 1;
        if (length >= 2)
        {
            NSUInteger escapeStep = first == '"' ? 2 : 1;
            while (cursor < length)
            {
                unichar character = [text characterAtIndex:cursor];
                if (character == first)
                    break;
                cursor += character == '\\' ? escapeStep : 1;
            }
        }
        start = cursor + 1;
    }

    for (NSUInteger cursor = start; cursor < length; cursor++)
    {
        if ([text characterAtIndex:cursor] == ':')
        {
            if (cursor + 1 == length)
                return cursor;
            unichar next = [text characterAtIndex:cursor + 1];
            if (next == ' ' || next == '\t')
                return cursor;
        }
    }
    return NSNotFound;
}

static NSString *OGYAMLQuotedString(NSString *text, NSUInteger *index)
{
    NSUInteger length = text.length;
    NSUInteger cursor = *index;
    if (cursor >= length)
        return nil;

    unichar quote = [text characterAtIndex:cursor];
    NSMutableString *result = [NSMutableString string];
    cursor++;
    if (cursor >= length)
        return nil;

    if (quote == '\'')
    {
        while (cursor < length)
        {
            unichar character = [text characterAtIndex:cursor];
            if (character == '\'')
            {
                if (cursor + 1 >= length || [text characterAtIndex:cursor + 1] != '\'')
                {
                    *index = cursor + 1;
                    return result;
                }
                [result appendString:@"'"];
                cursor += 2;
            }
            else
            {
                cursor++;
                [result appendFormat:@"%C", character];
            }
        }
        return nil;
    }

    while (cursor < length)
    {
        unichar character = [text characterAtIndex:cursor];
        if (character == quote)
        {
            *index = cursor + 1;
            return result;
        }
        if (character == '\\')
        {
            if (cursor + 1 >= length)
                return nil;
            unichar escaped = [text characterAtIndex:cursor + 1];
            cursor += 2;
            switch (escaped)
            {
                case 'n':
                    [result appendString:@"\n"];
                    break;
                case 'r':
                    [result appendString:@"\r"];
                    break;
                case 't':
                    [result appendString:@"\t"];
                    break;
                case 'u':
                {
                    if (cursor + 4 > length)
                    {
                        [result appendFormat:@"%C", escaped];
                        break;
                    }
                    NSString *hex = [text substringWithRange:NSMakeRange(cursor, 4)];
                    unsigned int value = 0;
                    NSScanner *scanner = [NSScanner scannerWithString:hex];
                    if ([scanner scanHexInt:&value])
                        [result appendFormat:@"%C", (unichar)value];
                    cursor += 4;
                    break;
                }
                case '0':
                    [result appendFormat:@"%C", (unichar)0];
                    break;
                default:
                    [result appendFormat:@"%C", escaped];
                    break;
            }
        }
        else
        {
            cursor++;
            [result appendFormat:@"%C", character];
        }
    }
    return nil;
}

static id OGYAMLScalarValue(NSString *text)
{
    NSString *trimmed = [text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
    if (trimmed.length == 0 || [trimmed isEqualToString:@"~"] || [trimmed isEqualToString:@"null"] || [trimmed isEqualToString:@"Null"] || [trimmed isEqualToString:@"NULL"])
        return [NSNull null];
    if ([trimmed isEqualToString:@"true"] || [trimmed isEqualToString:@"True"] || [trimmed isEqualToString:@"TRUE"])
        return [NSNumber numberWithBool:true];
    if ([trimmed isEqualToString:@"false"] || [trimmed isEqualToString:@"False"] || [trimmed isEqualToString:@"FALSE"])
        return [NSNumber numberWithBool:false];

    NSString *numeric = trimmed;
    if ([numeric hasPrefix:@"-"] || [numeric hasPrefix:@"+"])
        numeric = [numeric substringFromIndex:1];
    if (numeric.length != 0 && numeric.length <= 17)
    {
        NSCharacterSet *nonDigits = [[NSCharacterSet characterSetWithCharactersInString:@"0123456789"] invertedSet];
        NSRange invalid = [numeric rangeOfCharacterFromSet:nonDigits];
        if (invalid.location == NSNotFound && ([numeric characterAtIndex:0] != '0' || numeric.length == 1))
            return [NSNumber numberWithLongLong:[trimmed longLongValue]];
    }
    return trimmed;
}

static NSString *OGYAMLFlowScalar(NSString *text, NSUInteger *index, BOOL isKey)
{
    NSUInteger length = text.length;
    while (*index < length)
    {
        unichar character = [text characterAtIndex:*index];
        if (character != ' ' && character != '\t')
            break;
        (*index)++;
    }

    if (*index < length)
    {
        unichar character = [text characterAtIndex:*index];
        if (character == '"' || character == '\'')
            return OGYAMLQuotedString(text, index);
    }

    NSUInteger start = *index;
    while (*index < length)
    {
        unichar character = [text characterAtIndex:*index];
        if (character == ',' || character == ']' || character == '}')
            break;
        if (isKey && character == ':')
        {
            NSUInteger next = *index + 1;
            if (next == length)
                break;
            unichar nextCharacter = [text characterAtIndex:next];
            if (nextCharacter == ' ' || nextCharacter == ',' || nextCharacter == '}')
                break;
        }
        (*index)++;
    }

    NSString *substring = [text substringWithRange:NSMakeRange(start, *index - start)];
    if (!isKey)
        return OGYAMLScalarValue(substring);
    return [substring stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
}

static id OGYAMLFlowValue(NSString *text, NSUInteger *index);

static id OGYAMLFlowValue(NSString *text, NSUInteger *index)
{
    NSUInteger length = text.length;
    while (*index < length)
    {
        unichar character = [text characterAtIndex:*index];
        if (character != ' ' && character != '\t')
            break;
        (*index)++;
    }
    if (*index >= length)
        return [NSNull null];

    unichar opening = [text characterAtIndex:*index];
    if (opening != '{' && opening != '[')
        return OGYAMLFlowScalar(text, index, false);

    BOOL isDictionary = opening == '{';
    id container = isDictionary ? [NSMutableDictionary dictionary] : [NSMutableArray array];
    unichar closing = isDictionary ? '}' : ']';
    (*index)++;

    while (true)
    {
        while (*index < length)
        {
            unichar character = [text characterAtIndex:*index];
            if (character != ' ' && character != '\t')
                break;
            (*index)++;
        }
        if (*index >= length)
            return nil;
        if ([text characterAtIndex:*index] == closing)
        {
            (*index)++;
            return container;
        }

        if (isDictionary)
        {
            id key = OGYAMLFlowScalar(text, index, true);
            if (![key isKindOfClass:[NSString class]])
                return nil;
            while (*index < length)
            {
                unichar character = [text characterAtIndex:*index];
                if (character != ' ' && character != '\t')
                    break;
                (*index)++;
            }
            id value = [NSNull null];
            if (*index < length && [text characterAtIndex:*index] == ':')
            {
                (*index)++;
                value = OGYAMLFlowValue(text, index);
                if (value == nil)
                    return nil;
            }
            [container setObject:value forKey:key];
        }
        else
        {
            id value = OGYAMLFlowValue(text, index);
            if (value == nil)
                return nil;
            [container addObject:value];
        }

        while (*index < length)
        {
            unichar character = [text characterAtIndex:*index];
            if (character != ' ' && character != '\t')
                break;
            (*index)++;
        }
        if (*index < length && [text characterAtIndex:*index] == ',')
        {
            (*index)++;
            continue;
        }
        if (*index < length && [text characterAtIndex:*index] == closing)
            continue;
        return nil;
    }
}

- (id)valueFromText:(NSString *)text indent:(unsigned int)indent
{
    if (![text hasPrefix:@"|"] && ![text hasPrefix:@">"])
    {
        if ([text hasPrefix:@"{"] || [text hasPrefix:@"["])
        {
            NSMutableString *combined = [NSMutableString stringWithString:text];
            if (combined.length != 0)
            {
                NSInteger depth = 0;
                unichar quote = 0;
                NSUInteger cursor = 0;
                while (true)
                {
                    unichar character = [combined characterAtIndex:cursor];
                    if (quote != 0)
                    {
                        if (character == '\\' && quote == '"')
                        {
                            cursor++;
                            quote = '"';
                        }
                        else if (character == quote)
                        {
                            quote = 0;
                        }
                    }
                    else if (character == '"' || character == '\'')
                    {
                        quote = character;
                    }
                    else if (character == '{' || character == '[')
                    {
                        depth++;
                    }
                    else if (character == '}' || character == ']')
                    {
                        depth--;
                    }
                    else
                    {
                        quote = 0;
                    }

                    cursor++;
                    if (cursor >= combined.length)
                    {
                        if (depth < 1 || _index >= _count)
                            break;
                        [combined appendString:@" "];
                        NSString *nextLine = _lines[_index].text;
                        _index++;
                        [combined appendString:nextLine];
                        depth = 0;
                        quote = 0;
                        cursor = 0;
                        if (combined.length == 0)
                            break;
                    }
                }
            }
            NSUInteger flowIndex = 0;
            id value = OGYAMLFlowValue(combined, &flowIndex);
            return value != nil ? value : [NSNull null];
        }

        if (![text hasPrefix:@"\""] && ![text hasPrefix:@"'"])
        {
            if (![text hasPrefix:@"&"] && ![text hasPrefix:@"*"] && ![text hasPrefix:@"!"])
                return OGYAMLScalarValue(text);
            return [NSNull null];
        }

        NSUInteger quoteIndex = 0;
        id value = OGYAMLQuotedString(text, &quoteIndex);
        return value != nil ? value : [NSNull null];
    }

    BOOL folded = [text hasPrefix:@">"];
    NSMutableArray *lines = [NSMutableArray array];
    while (_index < _count)
    {
        OGYAMLLine *line = &_lines[_index];
        if (line->indent <= indent)
            break;
        _index++;
        [lines addObject:line->text];
    }
    return [lines componentsJoinedByString:folded ? @" " : @"\n"];
}

- (id)parseNodeAtIndent:(unsigned int)indent
{
    if (_index >= _count)
        return [NSNull null];
    NSString *text = _lines[_index].text;
    if ([text isEqualToString:@"-"] || [text hasPrefix:@"- "])
        return [self parseSequenceAtIndent:indent];
    return [self parseMappingAtIndent:indent];
}

- (id)parseNestedAfterIndent:(unsigned int)indent allowSequenceAtSameIndent:(BOOL)allowSequenceAtSameIndent
{
    if (_index >= _count)
        return [NSNull null];
    OGYAMLLine *line = &_lines[_index];
    if (line->indent > indent)
        return [self parseNodeAtIndent:indent];
    if (allowSequenceAtSameIndent && line->indent == indent)
    {
        NSString *text = line->text;
        if ([text isEqualToString:@"-"] || [text hasPrefix:@"- "])
            return [self parseSequenceAtIndent:indent];
    }
    return [NSNull null];
}

- (id)parseSequenceAtIndent:(unsigned int)indent
{
    NSMutableArray *result = [NSMutableArray array];
    while (_index < _count)
    {
        OGYAMLLine *line = &_lines[_index];
        if (line->indent != indent)
            break;
        NSString *text = line->text;
        if (![text isEqualToString:@"-"] && ![text hasPrefix:@"- "])
            break;

        NSString *rest = [[text substringFromIndex:1] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
        NSUInteger originalLength = text.length;
        NSUInteger restLength = rest.length;
        id value = nil;
        if (rest.length != 0)
        {
            if ([rest isEqualToString:@"-"] || [rest hasPrefix:@"- "] || OGYAMLFindMappingColon(rest) != NSNotFound)
            {
                unsigned int newIndent = (unsigned int)((originalLength - restLength) + indent);
                NSString *oldText = line->text;
                line->text = (__bridge NSString *)CFRetain((__bridge CFTypeRef)rest);
                line->indent = newIndent;
                CFRelease((__bridge CFTypeRef)oldText);
                value = [self parseNodeAtIndent:newIndent];
            }
            else
            {
                _index++;
                value = [self valueFromText:rest indent:indent];
            }
        }
        else
        {
            _index++;
            value = [self parseNestedAfterIndent:indent allowSequenceAtSameIndent:false];
        }
        [result addObject:value];
    }
    return result;
}

- (id)parseMappingAtIndent:(unsigned int)indent
{
    NSMutableDictionary *result = [NSMutableDictionary dictionary];
    while (_index < _count)
    {
        OGYAMLLine *line = &_lines[_index];
        if (line->indent != indent)
            break;
        NSString *text = line->text;
        if ([text isEqualToString:@"-"] || [text hasPrefix:@"- "])
            break;

        NSUInteger colon = OGYAMLFindMappingColon(text);
        if (colon == NSNotFound)
        {
            _index++;
            continue;
        }

        NSString *key = [[text substringToIndex:colon] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
        if (key.length >= 2 && ([key hasPrefix:@"\""] || [key hasPrefix:@"'"]) && [key characterAtIndex:key.length - 1] == [key characterAtIndex:0])
            key = [key substringWithRange:NSMakeRange(1, key.length - 2)];

        NSString *valueText = [[text substringFromIndex:colon + 1] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
        _index++;
        id value = valueText.length != 0 ? [self valueFromText:valueText indent:indent] : [self parseNestedAfterIndent:indent allowSequenceAtSameIndent:true];
        if (key.length != 0 && value != nil)
            [result setObject:value forKey:key];
    }

    while (_index < _count && _lines[_index].indent > indent)
        _index++;
    return result;
}

- (id)parseDocument
{
    if (_count != 0)
        return [self parseNodeAtIndent:_lines[0].indent];
    return nil;
}

@end

#endif
