import bisect
import gzip
import json
import re
import threading
from onegram import jcollections, jvm, package_resources
from onegram.jvm import JavaObject, java_class
UNIX_LINES = 1
CASE_INSENSITIVE = 2
COMMENTS = 4
MULTILINE = 8
LITERAL = 16
DOTALL = 32
UNICODE_CASE = 64
CANON_EQ = 128
UNICODE_CHARACTER_CLASS = 256
_lock = threading.Lock()
_categories = None
_cache = {}
_cache_order = []
_BLOCKS = {'BASICLATIN': [(0, 127)], 'LATIN1SUPPLEMENT': [(128, 255)], 'LATINEXTENDEDA': [(256, 383)], 'LATINEXTENDEDB': [(384, 591)], 'IPAEXTENSIONS': [(592, 687)], 'SPACINGMODIFIERLETTERS': [(688, 767)], 'COMBININGDIACRITICALMARKS': [(768, 879)], 'GREEK': [(880, 1023)], 'GREEKANDCOPTIC': [(880, 1023)], 'CYRILLIC': [(1024, 1279)], 'CYRILLICSUPPLEMENTARY': [(1280, 1327)], 'CYRILLICSUPPLEMENT': [(1280, 1327)], 'ARMENIAN': [(1328, 1423)], 'HEBREW': [(1424, 1535)], 'ARABIC': [(1536, 1791)], 'SYRIAC': [(1792, 1871)], 'THAANA': [(1920, 1983)], 'DEVANAGARI': [(2304, 2431)], 'BENGALI': [(2432, 2559)], 'THAI': [(3584, 3711)], 'LAO': [(3712, 3839)], 'TIBETAN': [(3840, 4095)], 'GEORGIAN': [(4256, 4351)], 'HANGULJAMO': [(4352, 4607)], 'LATINEXTENDEDADDITIONAL': [(7680, 7935)], 'GREEKEXTENDED': [(7936, 8191)], 'GENERALPUNCTUATION': [(8192, 8303)], 'SUPERSCRIPTSANDSUBSCRIPTS': [(8304, 8351)], 'CURRENCYSYMBOLS': [(8352, 8399)], 'LETTERLIKESYMBOLS': [(8448, 8527)], 'NUMBERFORMS': [(8528, 8591)], 'ARROWS': [(8592, 8703)], 'MATHEMATICALOPERATORS': [(8704, 8959)], 'MISCELLANEOUSTECHNICAL': [(8960, 9215)], 'ENCLOSEDALPHANUMERICS': [(9312, 9471)], 'BOXDRAWING': [(9472, 9599)], 'BLOCKELEMENTS': [(9600, 9631)], 'GEOMETRICSHAPES': [(9632, 9727)], 'MISCELLANEOUSSYMBOLS': [(9728, 9983)], 'DINGBATS': [(9984, 10175)], 'CJKSYMBOLSANDPUNCTUATION': [(12288, 12351)], 'HIRAGANA': [(12352, 12447)], 'KATAKANA': [(12448, 12543)], 'CJKUNIFIEDIDEOGRAPHS': [(19968, 40959)], 'HANGULSYLLABLES': [(44032, 55215)], 'HIGHSURROGATES': [(55296, 56191)], 'LOWSURROGATES': [(56320, 57343)], 'PRIVATEUSEAREA': [(57344, 63743)], 'CJKCOMPATIBILITYIDEOGRAPHS': [(63744, 64255)], 'ALPHABETICPRESENTATIONFORMS': [(64256, 64335)], 'ARABICPRESENTATIONFORMSA': [(64336, 65023)], 'VARIATIONSELECTORS': [(65024, 65039)], 'HALFWIDTHANDFULLWIDTHFORMS': [(65280, 65519)], 'SPECIALS': [(65520, 65535)], 'MISCELLANEOUSSYMBOLSANDPICTOGRAPHS': [(127744, 128511)], 'EMOTICONS': [(128512, 128591)], 'TRANSPORTANDMAPSYMBOLS': [(128640, 128767)], 'SUPPLEMENTALSYMBOLSANDPICTOGRAPHS': [(129280, 129535)]}
_SCRIPTS = {'LATIN': [(65, 90), (97, 122), (170, 170), (186, 186), (192, 214), (216, 246), (248, 591), (7680, 7935), (11360, 11391), (42784, 43007), (65313, 65338), (65345, 65370)], 'CYRILLIC': [(1024, 1327), (7296, 7311), (11744, 11775), (42560, 42655)], 'GREEK': [(880, 883), (885, 887), (890, 893), (895, 895), (900, 900), (902, 902), (904, 993), (1008, 1023), (7936, 8191)], 'ARABIC': [(1536, 1791), (1872, 1919), (2208, 2303), (64336, 65023), (65136, 65279)], 'HEBREW': [(1425, 1524), (64285, 64335)], 'HAN': [(11904, 12255), (12293, 12293), (12295, 12295), (12321, 12329), (12344, 12347), (13312, 19903), (19968, 40959), (63744, 64255), (131072, 196607)], 'HIRAGANA': [(12353, 12438), (12445, 12447)], 'KATAKANA': [(12449, 12538), (12541, 12543), (12784, 12799), (65382, 65437)], 'HANGUL': [(4352, 4607), (12592, 12687), (43360, 43391), (44032, 55215), (55216, 55295)], 'THAI': [(3585, 3642), (3648, 3675)], 'DEVANAGARI': [(2304, 2431), (43232, 43263)], 'ARMENIAN': [(1329, 1418), (64275, 64279)], 'GEORGIAN': [(4256, 4351), (7312, 7359), (11520, 11567)], 'COMMON': [(0, 64), (91, 96), (123, 169), (8192, 8303), (8352, 8399), (8448, 8527), (8592, 9215), (9472, 10175), (12288, 12292), (127744, 129791)]}

def _load_categories():
    global _categories
    if _categories is None:
        with _lock:
            if _categories is None:
                data = gzip.decompress(package_resources.root('onegram.res').joinpath('unicode.json.gz').read_bytes())
                _categories = {name: [tuple(item) for item in ranges] for name, ranges in json.loads(data)['categories'].items()}
    return _categories

def _category_ranges(names):
    categories = _load_categories()
    result = []
    for name in names:
        if len(name) == 1:
            for key, ranges in categories.items():
                if key[0] == name:
                    result.extend(ranges)
        else:
            result.extend(categories.get(name, ()))
    return _merge(result)

def _merge(ranges):
    ranges = sorted(ranges)
    merged = []
    for start, end in ranges:
        if merged and start <= merged[-1][1] + 1:
            merged[-1] = (merged[-1][0], max(merged[-1][1], end))
        else:
            merged.append((start, end))
    return merged

def _invert(ranges):
    result = []
    position = 0
    for start, end in _merge(ranges):
        if start > position:
            result.append((position, start - 1))
        position = end + 1
    if position <= 1114111:
        result.append((position, 1114111))
    return result
_POSIX = {'LOWER': [(97, 122)], 'UPPER': [(65, 90)], 'ASCII': [(0, 127)], 'ALPHA': [(65, 90), (97, 122)], 'DIGIT': [(48, 57)], 'ALNUM': [(48, 57), (65, 90), (97, 122)], 'PUNCT': [(33, 47), (58, 64), (91, 96), (123, 126)], 'GRAPH': [(33, 126)], 'PRINT': [(32, 126)], 'BLANK': [(32, 32), (9, 9)], 'CNTRL': [(0, 31), (127, 127)], 'XDIGIT': [(48, 57), (65, 70), (97, 102)], 'SPACE': [(9, 13), (32, 32)]}
_UNICODE_POSIX = {'LOWER': ['Ll'], 'UPPER': ['Lu'], 'ALPHA': ['L', 'Nl'], 'DIGIT': ['Nd'], 'ALNUM': ['L', 'Nl', 'Nd'], 'PUNCT': ['P'], 'GRAPH': ['L', 'M', 'N', 'P', 'S'], 'PRINT': ['L', 'M', 'N', 'P', 'S', 'Zs'], 'SPACE': ['Z']}
_ALIASES = {'LETTER': 'L', 'UPPERCASELETTER': 'Lu', 'LOWERCASELETTER': 'Ll', 'TITLECASELETTER': 'Lt', 'MODIFIERLETTER': 'Lm', 'OTHERLETTER': 'Lo', 'MARK': 'M', 'NUMBER': 'N', 'DECIMALDIGITNUMBER': 'Nd', 'PUNCTUATION': 'P', 'SYMBOL': 'S', 'SEPARATOR': 'Z', 'OTHER': 'C', 'CONTROL': 'Cc', 'FORMAT': 'Cf', 'SURROGATE': 'Cs', 'PRIVATEUSE': 'Co', 'UNASSIGNED': 'Cn', 'CURRENCYSYMBOL': 'Sc', 'MATHSYMBOL': 'Sm', 'SPACESEPARATOR': 'Zs'}

def property_ranges(name, unicode_classes=False):
    raw = name
    key = name.replace('_', '').replace(' ', '').replace('-', '')
    upper = key.upper()
    if upper.startswith('IN') and upper[2:] in _BLOCKS:
        return list(_BLOCKS[upper[2:]])
    if upper.startswith('BLOCK=') and upper[6:] in _BLOCKS:
        return list(_BLOCKS[upper[6:]])
    if upper.startswith('IS'):
        rest = upper[2:]
        if rest in _SCRIPTS:
            return list(_SCRIPTS[rest])
        if rest in ('ALPHABETIC', 'LETTER'):
            return _category_ranges(['L', 'Nl']) if rest == 'ALPHABETIC' else _category_ranges(['L'])
        if rest == 'IDEOGRAPHIC':
            return list(_SCRIPTS['HAN'])
        if rest in ('WHITESPACE', 'WHITE_SPACE'):
            return _merge([(9, 13), (32, 32), (133, 133)] + _category_ranges(['Z']))
        if rest in ('DIGIT',):
            return _category_ranges(['Nd'])
        if rest in ('UPPERCASE',):
            return _category_ranges(['Lu'])
        if rest in ('LOWERCASE',):
            return _category_ranges(['Ll'])
        if rest in ('PUNCTUATION',):
            return _category_ranges(['P'])
        if rest in ('EMOJI',):
            return [(35, 35), (42, 42), (48, 57), (169, 169), (174, 174), (8252, 8252), (8265, 8265), (8482, 8482), (8505, 8505), (8596, 8618), (8986, 9215), (9410, 9410), (9642, 10175), (10548, 10549), (11013, 11093), (12336, 12336), (12349, 12349), (12951, 12953), (126976, 129791)]
        upper = rest
        key = key[2:]
    if upper.startswith('SCRIPT=') and upper[7:] in _SCRIPTS:
        return list(_SCRIPTS[upper[7:]])
    if upper.startswith(('GC=', 'GENERALCATEGORY=')):
        key = key.split('=', 1)[1]
        upper = key.upper()
    if upper in _ALIASES:
        return _category_ranges([_ALIASES[upper]])
    if upper.startswith('JAVA'):
        method = upper[4:]
        mapping = {'LOWERCASE': ['Ll'], 'UPPERCASE': ['Lu'], 'WHITESPACE': None, 'MIRRORED': None, 'LETTER': ['L'], 'DIGIT': ['Nd'], 'LETTERORDIGIT': ['L', 'Nd'], 'ALPHABETIC': ['L', 'Nl'], 'IDEOGRAPHIC': None, 'TITLECASE': ['Lt'], 'SPACECHAR': ['Z'], 'DEFINED': None, 'ISOCONTROL': None}
        categories = mapping.get(method)
        if method == 'WHITESPACE':
            return _merge([(9, 13), (28, 31)] + [item for item in _category_ranges(['Z']) if item not in ((160, 160),)])
        if method == 'ISOCONTROL':
            return [(0, 31), (127, 159)]
        if method == 'DEFINED':
            return _invert(_category_ranges(['Cn']))
        if method == 'IDEOGRAPHIC':
            return list(_SCRIPTS['HAN'])
        if categories is not None:
            return _category_ranges(categories)
    if upper in _POSIX:
        if unicode_classes and upper in _UNICODE_POSIX:
            return _category_ranges(_UNICODE_POSIX[upper])
        return list(_POSIX[upper])
    if key in _load_categories() or (len(key) == 1 and key in 'LMNPSZC'):
        return _category_ranges([key])
    if len(key) == 2 and key[0].upper() + key[1].lower() in _load_categories():
        return _category_ranges([key[0].upper() + key[1].lower()])
    if len(key) == 1 and key.upper() in 'LMNPSZC':
        return _category_ranges([key.upper()])
    raise _syntax('Unknown character property name {%s}' % raw, raw, 0)

def _class_text(ranges):
    parts = []
    for start, end in ranges:
        if start == end:
            parts.append(_escape_code(start))
        elif end == start + 1:
            parts.append(_escape_code(start) + _escape_code(end))
        else:
            parts.append('%s-%s' % (_escape_code(start), _escape_code(end)))
    return ''.join(parts)

def _escape_code(code):
    if code < 256:
        return '\\x%02x' % code
    if code < 65536:
        return '\\u%04x' % code
    return '\\U%08x' % code

def _syntax(description, pattern, index):
    exception = jvm.require_class('java.util.regex.PatternSyntaxException')._python_class
    return exception(description, pattern, index)

class _Translator(object):

    def __init__(self, pattern, flags):
        self.pattern = pattern
        self.flags = flags
        self.index = 0
        self.output = []
        self.groups = 0
        self.names = {}
        self.comments = bool(flags & COMMENTS)

    def error(self, message):
        return _syntax(message, self.pattern, self.index)

    def peek(self, offset=0):
        position = self.index + offset
        return self.pattern[position] if position < len(self.pattern) else ''

    def translate(self):
        if self.flags & LITERAL:
            return re.escape(self.pattern)
        while self.index < len(self.pattern):
            self.output.append(self.atom())
        return ''.join(self.output)

    def atom(self):
        char = self.pattern[self.index]
        if char == '\\':
            return self.escape(False)
        if char == '[':
            ranges, negated, literal = self.char_class()
            return literal
        if char == '(':
            return self.group_open()
        if char == '$':
            self.index += 1
            if self.flags & UNIX_LINES:
                return '(?=\\n|\\Z)' if self.flags & MULTILINE else '(?=\\n?\\Z)'
            if self.flags & MULTILINE:
                return '(?=[\\n\\r\\x85\\u2028\\u2029]|\\Z)'
            return '(?=(?:\\r\\n|[\\n\\r\\x85\\u2028\\u2029])?\\Z)'
        if char == '^' and self.flags & MULTILINE and (not self.flags & UNIX_LINES):
            self.index += 1
            return '(?:(?<=[\\n\\r\\x85\\u2028\\u2029])(?!\\Z)|\\A)'
        if char == '.' and (not self.flags & DOTALL) and (not self.flags & UNIX_LINES):
            self.index += 1
            return '[^\\n\\r\\u0085\\u2028\\u2029]'
        if self.comments and char in ' \t\n\r\x0c\x0b':
            self.index += 1
            return ''
        if self.comments and char == '#':
            end = self.pattern.find('\n', self.index)
            self.index = len(self.pattern) if end < 0 else end + 1
            return ''
        self.index += 1
        return char

    def group_open(self):
        pattern = self.pattern
        self.index += 1
        if pattern.startswith('?<', self.index) and self.index + 2 < len(pattern) and (pattern[self.index + 2] not in '=!'):
            end = pattern.index('>', self.index)
            name = pattern[self.index + 2:end]
            self.groups += 1
            self.names[name] = self.groups
            self.index = end + 1
            return '(?P<%s>' % name
        if pattern.startswith('?', self.index):
            match = re.match('\\?([idmsuxU-]*)(:|\\))', pattern[self.index:])
            if match is not None and match.group(1):
                self.index += match.end()
                flags = match.group(1)
                positive, _, negative = flags.partition('-')
                mapping = {'i': 'i', 'm': 'm', 's': 's', 'x': 'x'}
                python_positive = ''.join((mapping[item] for item in positive if item in mapping))
                python_negative = ''.join((mapping[item] for item in negative if item in mapping))
                if 'x' in positive:
                    self.comments = True
                if 'x' in negative:
                    self.comments = False
                if 'd' in positive:
                    self.flags |= UNIX_LINES
                if match.group(2) == ')':
                    if not python_positive and (not python_negative):
                        return ''
                    if python_negative:
                        return '(?%s-%s:' % (python_positive, python_negative) + self.remaining_scope()
                    return '(?%s:' % python_positive + self.remaining_scope()
                if python_negative:
                    return '(?%s-%s:' % (python_positive, python_negative)
                return '(?%s:' % python_positive if python_positive else '(?:'
            return '('
        self.groups += 1
        return '('

    def remaining_scope(self):
        depth = 0
        output = []
        while self.index < len(self.pattern):
            char = self.pattern[self.index]
            if char == ')' and depth == 0:
                break
            if char == '(':
                depth += 1
            elif char == ')':
                depth -= 1
            output.append(self.atom())
        return ''.join(output) + ')'

    def escape(self, inside_class):
        pattern = self.pattern
        self.index += 1
        if self.index >= len(pattern):
            raise self.error('Unexpected internal error')
        char = pattern[self.index]
        self.index += 1
        if char == 'Q':
            end = pattern.find('\\E', self.index)
            text = pattern[self.index:] if end < 0 else pattern[self.index:end]
            self.index = len(pattern) if end < 0 else end + 2
            return ''.join((re.escape(item) if not inside_class else _class_escape(item) for item in text))
        if char in 'pP':
            if self.peek() == '{':
                end = pattern.index('}', self.index)
                name = pattern[self.index + 1:end]
                self.index = end + 1
            else:
                name = self.peek()
                self.index += 1
            negated = char == 'P'
            if name.startswith('^'):
                negated = not negated
                name = name[1:]
            ranges = property_ranges(name, bool(self.flags & UNICODE_CHARACTER_CLASS))
            if negated:
                ranges = _invert(ranges)
            return _class_text(ranges) if inside_class else '[%s]' % _class_text(ranges)
        if char == 'h':
            text = '\\t \\xa0\\u1680\\u180e\\u2000-\\u200a\\u202f\\u205f\\u3000'
            return text if inside_class else '[%s]' % text
        if char == 'H':
            text = '\\t \\xa0\\u1680\\u180e\\u2000-\\u200a\\u202f\\u205f\\u3000'
            if inside_class:
                return _class_text(_invert([(9, 9), (32, 32), (160, 160), (5760, 5760), (6158, 6158), (8192, 8202), (8239, 8239), (8287, 8287), (12288, 12288)]))
            return '[^%s]' % text
        if char == 'v':
            text = '\\n\\x0b\\f\\r\\x85\\u2028\\u2029'
            return text if inside_class else '[%s]' % text
        if char == 'V':
            if inside_class:
                return _class_text(_invert([(10, 13), (133, 133), (8232, 8233)]))
            return '[^\\n\\x0b\\f\\r\\x85\\u2028\\u2029]'
        if char == 'R':
            return '(?:\\r\\n|[\\n\\x0b\\f\\r\\x85\\u2028\\u2029])'
        if char == 'X':
            return '(?:\\P{M}\\p{M}*)'.replace('\\P{M}', '[%s]' % _class_text(_invert(_category_ranges(['M'])))).replace('\\p{M}', '[%s]' % _class_text(_category_ranges(['M'])))
        if char == 'z':
            return '\\Z'
        if char == 'Z':
            return '(?=\\n?\\Z)'
        if char == 'G':
            return '(?<![\\s\\S])' if self.output == [] else ''
        if char == 'k' and self.peek() == '<':
            end = pattern.index('>', self.index)
            name = pattern[self.index + 1:end]
            self.index = end + 1
            return '(?P=%s)' % name
        if char == 'x' and self.peek() == '{':
            end = pattern.index('}', self.index)
            code = int(pattern[self.index + 1:end], 16)
            self.index = end + 1
            return _escape_code(code)
        if char == 'c':
            control = pattern[self.index]
            self.index += 1
            return _escape_code(ord(control) ^ 64)
        if char == '0':
            digits = ''
            while len(digits) < 3 and self.peek() in '01234567' and self.peek():
                digits += self.peek()
                self.index += 1
            if not digits:
                raise self.error('Illegal octal escape sequence')
            return _escape_code(int(digits, 8))
        if char == 'e':
            return '\\x1b'
        if char == 'a':
            return '\\x07'
        if char.isdigit() and (not inside_class):
            digits = char
            while self.peek().isdigit() and int(digits + self.peek()) <= self.groups:
                digits += self.peek()
                self.index += 1
            return '(?:\\%s)' % digits
        if char in 'dDwWsS' and self.flags & UNICODE_CHARACTER_CLASS:
            mapping = {'d': ['Nd'], 'w': ['L', 'Mn', 'Nd', 'Pc'], 's': ['Z']}
            ranges = _category_ranges(mapping[char.lower()])
            if char.lower() == 's':
                ranges = _merge(ranges + [(9, 13)])
            if char.isupper():
                ranges = _invert(ranges)
            return _class_text(ranges) if inside_class else '[%s]' % _class_text(ranges)
        if char in 'dDwWsS':
            ascii_classes = {'d': '0-9', 'w': 'a-zA-Z_0-9', 's': ' \\t\\n\\x0b\\f\\r'}
            text = ascii_classes[char.lower()]
            if char.isupper():
                if inside_class:
                    mapping = {'d': [(48, 57)], 'w': [(48, 57), (65, 90), (95, 95), (97, 122)], 's': [(9, 13), (32, 32)]}
                    return _class_text(_invert(mapping[char.lower()]))
                return '[^%s]' % text
            return text if inside_class else '[%s]' % text
        if char in 'bB':
            return '\\' + char if not inside_class else '\\x08' if char == 'b' else 'B'
        if char in 'tnrfAu':
            if char == 'u':
                code = pattern[self.index:self.index + 4]
                self.index += 4
                return _escape_code(int(code, 16))
            return '\\' + char
        if char.isalpha():
            raise self.error('Illegal/unsupported escape sequence')
        return re.escape(char) if not inside_class else _class_escape(char)

    def char_class(self):
        pattern = self.pattern
        start = self.index
        self.index += 1
        negated = False
        if self.peek() == '^':
            negated = True
            self.index += 1
        items = []
        intersections = []
        first = True
        while True:
            if self.index >= len(pattern):
                self.index = start
                raise self.error('Unclosed character class')
            char = pattern[self.index]
            if char == ']' and (not first):
                self.index += 1
                break
            first = False
            if char == '[':
                nested, nested_negated, _literal = self.char_class()
                items.append(('ranges', nested))
                continue
            if char == '&' and self.peek(1) == '&':
                self.index += 2
                intersections.append(items)
                items = []
                continue
            if char == '\\':
                escaped = self.escape(True)
                items.append(('text', escaped))
                continue
            self.index += 1
            if self.peek() == '-' and self.peek(1) not in (']', '') and (self.peek(1) != '['):
                self.index += 1
                end_char = pattern[self.index]
                if end_char == '\\':
                    end_text = self.escape(True)
                    end_code = _decode_class_literal(end_text)
                else:
                    self.index += 1
                    end_code = ord(end_char)
                items.append(('ranges', [(ord(char), end_code)]))
                continue
            items.append(('ranges', [(ord(char), ord(char))]))
        groups = intersections + [items]
        sets = [_items_ranges(group, self.flags) for group in groups]
        ranges = sets[0]
        for other in sets[1:]:
            ranges = _intersect(ranges, other)
        if negated:
            ranges = _invert(ranges)
        literal = '[%s]' % _class_text(ranges) if ranges else '(?!)'
        return (ranges, negated, literal)

def _decode_class_literal(text):
    if text.startswith('\\x'):
        return int(text[2:4], 16)
    if text.startswith('\\u'):
        return int(text[2:6], 16)
    if text.startswith('\\U'):
        return int(text[2:10], 16)
    if text.startswith('\\') and len(text) == 2:
        return ord({'t': '\t', 'n': '\n', 'r': '\r', 'f': '\x0c'}.get(text[1], text[1]))
    return ord(text[-1])

def _items_ranges(items, flags):
    ranges = []
    for kind, value in items:
        if kind == 'ranges':
            ranges.extend(value)
        else:
            ranges.extend(_parse_class_text(value))
    return _merge(ranges)

def _parse_class_text(text):
    result = []
    index = 0

    def read():
        nonlocal index
        if text[index] == '\\':
            kind = text[index + 1]
            if kind == 'x':
                value = int(text[index + 2:index + 4], 16)
                index += 4
                return value
            if kind == 'u':
                value = int(text[index + 2:index + 6], 16)
                index += 6
                return value
            if kind == 'U':
                value = int(text[index + 2:index + 10], 16)
                index += 10
                return value
            mapping = {'t': 9, 'n': 10, 'r': 13, 'f': 12}
            value = mapping.get(kind, ord(kind))
            index += 2
            return value
        value = ord(text[index])
        index += 1
        return value
    while index < len(text):
        if text.startswith('0-9', index) or text.startswith('a-z', index) or text.startswith('A-Z', index):
            result.append((ord(text[index]), ord(text[index + 2])))
            index += 3
            continue
        start = read()
        if index < len(text) and text[index] == '-' and (index + 1 < len(text)):
            index += 1
            end = read()
            result.append((start, end))
        else:
            result.append((start, start))
    return result

def _intersect(left, right):
    result = []
    i = j = 0
    while i < len(left) and j < len(right):
        start = max(left[i][0], right[j][0])
        end = min(left[i][1], right[j][1])
        if start <= end:
            result.append((start, end))
        if left[i][1] < right[j][1]:
            i += 1
        else:
            j += 1
    return result

def _class_escape(char):
    if char in '\\]^-[':
        return '\\' + char
    return char

def translate(expression, flags=0):
    return _Translator(str(expression), flags).translate()

def _python_flags(flags):
    result = 0
    if flags & CASE_INSENSITIVE:
        result |= re.IGNORECASE
    if flags & MULTILINE:
        result |= re.MULTILINE
    if flags & DOTALL:
        result |= re.DOTALL
    if not flags & UNICODE_CASE and flags & CASE_INSENSITIVE and (not flags & UNICODE_CHARACTER_CLASS):
        result |= 0
    return result

def compile_pattern(expression, flags=0):
    key = (expression, flags)
    cached = _cache.get(key)
    if cached is not None:
        return cached
    try:
        compiled = re.compile(translate(expression, flags), _python_flags(flags))
    except re.error as error:
        raise _syntax(str(error), str(expression), error.pos if error.pos is not None else -1)
    with _lock:
        _cache[key] = compiled
        _cache_order.append(key)
        if len(_cache_order) > 256:
            _cache.pop(_cache_order.pop(0), None)
    return compiled

def translate_replacement(replacement):
    text = str(replacement)
    parts = []
    index = 0
    while index < len(text):
        char = text[index]
        if char == '\\':
            index += 1
            if index >= len(text):
                raise jvm.require_class('java.lang.IllegalArgumentException')._python_class('character to be escaped is missing')
            parts.append(('literal', text[index]))
            index += 1
        elif char == '$':
            index += 1
            if index >= len(text):
                raise jvm.require_class('java.lang.IllegalArgumentException')._python_class('Illegal group reference: group index is missing')
            if text[index] == '{':
                end = text.find('}', index)
                if end < 0:
                    raise jvm.require_class('java.lang.IllegalArgumentException')._python_class("named capturing group is missing trailing '}'")
                parts.append(('name', text[index + 1:end]))
                index = end + 1
            elif text[index].isdigit():
                digits = text[index]
                index += 1
                while index < len(text) and text[index].isdigit():
                    digits += text[index]
                    index += 1
                parts.append(('group', digits))
            else:
                raise jvm.require_class('java.lang.IllegalArgumentException')._python_class('Illegal group reference')
        else:
            parts.append(('literal', char))
            index += 1

    def replace(match):
        output = []
        for kind, value in parts:
            if kind == 'literal':
                output.append(value)
            elif kind == 'name':
                try:
                    group = match.group(value)
                except IndexError:
                    raise jvm.require_class('java.lang.IllegalArgumentException')._python_class('No group with name {%s}' % value)
                output.append(group or '')
            else:
                number = int(value)
                while number > match.re.groups and number >= 10:
                    number //= 10
                if number > match.re.groups:
                    raise jvm.require_class('java.lang.IndexOutOfBoundsException')._python_class('No group %d' % number)
                output.append(match.group(number) or '')
                consumed = len(str(number))
                if consumed < len(value):
                    output.append(value[consumed:])
        return ''.join(output)
    return replace
_META = set('.$|()[{^?*+\\')

def split(text, expression, limit=0, with_delimiters=False):
    text = str(text)
    expression = str(expression)
    if not with_delimiters and (len(expression) == 1 and expression not in _META or (len(expression) == 2 and expression[0] == '\\' and (not expression[1].isalnum()))):
        separator = expression[-1]
        pieces = text.split(separator) if limit <= 0 else text.split(separator, limit - 1)
        if limit == 0:
            while pieces and pieces[-1] == '':
                pieces.pop()
            if not pieces:
                return [] if text else ['']
        return pieces
    pattern = compile_pattern(expression)
    result = []
    position = 0
    for match in pattern.finditer(text):
        if limit > 0 and len(result) >= limit - 1:
            break
        if match.end() == 0:
            continue
        if match.start() == match.end() and match.start() >= len(text):
            continue
        if position == 0 and match.start() == 0 and (match.end() == 0):
            continue
        result.append(text[position:match.start()])
        if with_delimiters:
            result.append(match.group(0))
        position = match.end()
    if position == 0 and (not result):
        return [text]
    result.append(text[position:])
    if limit == 0:
        while result and result[-1] == '':
            result.pop()
    return result

class _IndexMap(object):

    def __init__(self, text):
        self.text = text
        self.astral = None
        if not text.isascii():
            positions = [index for index, char in enumerate(text) if ord(char) > 65535]
            if positions:
                self.astral = positions

    def to_java(self, index):
        if index < 0 or self.astral is None:
            return index
        return index + bisect.bisect_left(self.astral, index)

    def to_python(self, index):
        if index < 0 or self.astral is None:
            return index
        low, high = (0, len(self.text))
        while low < high:
            middle = (low + high) // 2
            if self.to_java(middle) < index:
                low = middle + 1
            else:
                high = middle
        return low

@java_class('java.util.regex.Pattern')
class Pattern(JavaObject):
    UNIX_LINES = UNIX_LINES
    CASE_INSENSITIVE = CASE_INSENSITIVE
    COMMENTS = COMMENTS
    MULTILINE = MULTILINE
    LITERAL = LITERAL
    DOTALL = DOTALL
    UNICODE_CASE = UNICODE_CASE
    CANON_EQ = CANON_EQ
    UNICODE_CHARACTER_CLASS = UNICODE_CHARACTER_CLASS

    def __init__(self, expression, flags=0):
        self._expression = str(expression)
        self._flags = int(flags)
        self._compiled = compile_pattern(self._expression, self._flags)

    @staticmethod
    def compile(expression, flags=0):
        return Pattern(expression, flags)

    @staticmethod
    def matches(expression, text):
        return compile_pattern(str(expression)).fullmatch(_text(text)) is not None

    @staticmethod
    def quote(text):
        text = str(text)
        if '\\E' not in text:
            return '\\Q' + text + '\\E'
        return '\\Q' + text.replace('\\E', '\\E\\\\E\\Q') + '\\E'

    def matcher(self, text):
        return Matcher(self, _text(text))

    def pattern(self):
        return self._expression

    def toString(self):
        return self._expression

    def flags(self):
        return self._flags

    def split(self, text, limit=0):
        return jvm.array_type('java.lang.String')(_split_compiled(self, _text(text), int(limit)))

    def splitWithDelimiters(self, text, limit=0):
        return jvm.array_type('java.lang.String')(_split_compiled(self, _text(text), int(limit), True))

    def splitAsStream(self, text):
        from onegram import jstreams
        return jstreams.Stream(iter(_split_compiled(self, _text(text), 0)))

    def asPredicate(self):
        from onegram.emulation import java_util_collections
        return java_util_collections._lambda('test', lambda value: self._compiled.search(_text(value)) is not None)

    def asMatchPredicate(self):
        from onegram.emulation import java_util_collections
        return java_util_collections._lambda('test', lambda value: self._compiled.fullmatch(_text(value)) is not None)

    def namedGroups(self):
        return jcollections.UnmodifiableMap(jcollections.HashMap(dict(self._compiled.groupindex)))

def _split_compiled(pattern, text, limit, with_delimiters=False):
    if pattern._flags == 0:
        return split(text, pattern._expression, limit, with_delimiters)
    result = []
    position = 0
    for match in pattern._compiled.finditer(text):
        if limit > 0 and len(result) >= limit - 1:
            break
        if match.end() == 0:
            continue
        result.append(text[position:match.start()])
        if with_delimiters:
            result.append(match.group(0))
        position = match.end()
    if not result:
        return [text]
    result.append(text[position:])
    if limit == 0:
        while result and result[-1] == '':
            result.pop()
    return result

def _text(value):
    if value is None:
        raise jvm.require_class('java.lang.NullPointerException')._python_class()
    if isinstance(value, str):
        return value
    return str(value.toString())

@java_class('java.util.regex.MatchResult')
class MatchResult(JavaObject):

    def __init__(self, match, index_map, pattern):
        self._match = match
        self._map = index_map
        self._pattern = pattern

    def _require(self):
        if self._match is None:
            raise jvm.require_class('java.lang.IllegalStateException')._python_class('No match found')
        return self._match

    def _group_index(self, group):
        if isinstance(group, str):
            if group not in self._pattern._compiled.groupindex:
                raise jvm.require_class('java.lang.IllegalArgumentException')._python_class('No group with name <%s>' % group)
            return group
        group = int(group)
        if group < 0 or group > self._pattern._compiled.groups:
            raise jvm.require_class('java.lang.IndexOutOfBoundsException')._python_class('No group %d' % group)
        return group

    def group(self, group=0):
        return self._require().group(self._group_index(group))

    def start(self, group=0):
        return self._map.to_java(self._require().start(self._group_index(group)))

    def end(self, group=0):
        return self._map.to_java(self._require().end(self._group_index(group)))

    def groupCount(self):
        return self._pattern._compiled.groups

    def hasMatch(self):
        return self._match is not None

    def namedGroups(self):
        return self._pattern.namedGroups()

@java_class('java.util.regex.Matcher')
class Matcher(MatchResult):

    def __init__(self, pattern, text):
        MatchResult.__init__(self, None, _IndexMap(text), pattern)
        self._text = text
        self._region_start = 0
        self._region_end = len(text)
        self._position = 0
        self._append_position = 0
        self._hit_end = False
        self._modification = 0

    @staticmethod
    def quoteReplacement(text):
        text = str(text)
        if '\\' not in text and '$' not in text:
            return text
        return text.replace('\\', '\\\\').replace('$', '\\$')

    def pattern(self):
        return self._pattern

    def usePattern(self, pattern):
        if pattern is None:
            raise jvm.require_class('java.lang.IllegalArgumentException')._python_class('Pattern cannot be null')
        self._pattern = pattern
        self._match = None
        return self

    def reset(self, *arguments):
        if arguments:
            self._text = _text(arguments[0])
            self._map = _IndexMap(self._text)
        self._region_start = 0
        self._region_end = len(self._text)
        self._position = 0
        self._append_position = 0
        self._match = None
        self._hit_end = False
        self._modification += 1
        return self

    def region(self, start, end):
        python_start = self._map.to_python(int(start))
        python_end = self._map.to_python(int(end))
        if python_start < 0 or python_start > len(self._text) or python_end < python_start or (python_end > len(self._text)):
            raise jvm.require_class('java.lang.IndexOutOfBoundsException')._python_class('start')
        self.reset()
        self._region_start = python_start
        self._region_end = python_end
        self._position = python_start
        return self

    def regionStart(self):
        return self._map.to_java(self._region_start)

    def regionEnd(self):
        return self._map.to_java(self._region_end)

    def _record(self, match):
        self._match = match
        self._hit_end = match is None or match.end() >= self._region_end
        return match is not None

    def matches(self):
        match = self._pattern._compiled.fullmatch(self._text, self._region_start, self._region_end)
        if self._record(match):
            self._position = match.end()
        return match is not None

    def lookingAt(self):
        match = self._pattern._compiled.match(self._text, self._region_start, self._region_end)
        if self._record(match):
            self._position = match.end()
        return match is not None

    def find(self, *start):
        if start:
            position = self._map.to_python(int(start[0]))
            if position < 0 or position > len(self._text):
                raise jvm.require_class('java.lang.IndexOutOfBoundsException')._python_class('Illegal start index')
            self.reset()
            self._position = position
        if self._position > self._region_end:
            self._match = None
            self._hit_end = True
            return False
        match = self._pattern._compiled.search(self._text, self._position, self._region_end)
        if not self._record(match):
            self._position = self._region_end + 1
            return False
        self._position = match.end() if match.end() > match.start() else match.end() + 1
        return True

    def hitEnd(self):
        return self._hit_end

    def requireEnd(self):
        return False

    def toMatchResult(self):
        return MatchResult(self._match, self._map, self._pattern)

    def _replacement(self, replacement):
        if isinstance(replacement, str):
            return translate_replacement(replacement)
        return lambda match: Matcher.quoteReplacement('') + str(jcollections._call(replacement, MatchResult(match, self._map, self._pattern), method='apply'))

    def replaceAll(self, replacement):
        self.reset()
        if isinstance(replacement, str):
            return self._pattern._compiled.sub(translate_replacement(replacement), self._text)
        output = []
        position = 0
        for match in self._pattern._compiled.finditer(self._text):
            output.append(self._text[position:match.start()])
            self._match = match
            value = str(jcollections._call(replacement, MatchResult(match, self._map, self._pattern), method='apply'))
            output.append(translate_replacement(value)(match))
            position = match.end()
        output.append(self._text[position:])
        return ''.join(output)

    def replaceFirst(self, replacement):
        self.reset()
        if isinstance(replacement, str):
            return self._pattern._compiled.sub(translate_replacement(replacement), self._text, count=1)
        match = self._pattern._compiled.search(self._text)
        if match is None:
            return self._text
        value = str(jcollections._call(replacement, MatchResult(match, self._map, self._pattern), method='apply'))
        return self._text[:match.start()] + translate_replacement(value)(match) + self._text[match.end():]

    def appendReplacement(self, builder, replacement):
        match = self._require()
        builder.append(self._text[self._append_position:match.start()])
        builder.append(translate_replacement(replacement)(match))
        self._append_position = match.end()
        return self

    def appendTail(self, builder):
        builder.append(self._text[self._append_position:])
        return builder

    def results(self):
        from onegram import jstreams
        self.reset()
        matches = [MatchResult(match, self._map, self._pattern) for match in self._pattern._compiled.finditer(self._text)]
        return jstreams.Stream(iter(matches))

    def toString(self):
        return 'java.util.regex.Matcher[pattern=%s region=%d,%d lastmatch=%s]' % (self._pattern._expression, self.regionStart(), self.regionEnd(), self._match.group(0) if self._match is not None else '')

def _syntax_exception():
    base = jvm.require_class('java.lang.IllegalArgumentException')._python_class

    class PatternSyntaxException(base):
        java_name = 'java.util.regex.PatternSyntaxException'

        def __init__(self, description, pattern, index):
            base.__init__(self, description)
            self._description = description
            self._pattern = pattern
            self._index = index

        def getDescription(self):
            return self._description

        def getPattern(self):
            return self._pattern

        def getIndex(self):
            return self._index

        def getMessage(self):
            text = '%s near index %d\n%s' % (self._description, self._index, self._pattern)
            if self._index >= 0:
                text += '\n' + ' ' * self._index + '^'
            return text
    return jvm.register(PatternSyntaxException, 'java.util.regex.PatternSyntaxException')
PatternSyntaxException = _syntax_exception()
