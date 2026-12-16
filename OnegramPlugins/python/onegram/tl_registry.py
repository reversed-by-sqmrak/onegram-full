def hookable_constructors(schema=None):
    if schema is None:
        from onegram import tl_schema as schema
    constructors = []
    for row in schema.CLASSES:
        name, constructor, tl_name, tl_type, is_method = row[2], row[6], row[7], row[8], row[9]
        if tl_name is None or constructor is None:
            continue
        if is_method:
            category = 'request'
        elif tl_type == 'Update':
            category = 'update'
        elif tl_type == 'Updates':
            category = 'updates'
        else:
            continue
        constructors.append((constructor & 4294967295, name, category))
    return tuple(constructors)

