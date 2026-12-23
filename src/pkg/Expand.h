#ifndef EXPAND_H
#define EXPAND_H

// pkgutil --expand: unpacks the flat package into a directory it creates; throws on failure
void expandPackage(const char* package, const char* directory);

#endif
