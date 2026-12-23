#ifndef ARCHIVEPATH_H
#define ARCHIVEPATH_H
#include <string>

// An archive entry is relative to the destination directory, so no component may climb out of it
inline bool isSafeArchivePath(const std::string& name)
{
	size_t pos = 0;

	while (pos <= name.length())
	{
		size_t end = name.find('/', pos);
		if (end == std::string::npos)
			end = name.length();
		if (name.compare(pos, end - pos, "..") == 0)
			return false;
		pos = end + 1;
	}
	return true;
}

#endif
