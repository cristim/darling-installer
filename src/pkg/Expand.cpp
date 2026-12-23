#include "Expand.h"
#include <algorithm>
#include <cerrno>
#include <cstring>
#include <map>
#include <memory>
#include <stdexcept>
#include <string>
#include <fcntl.h>
#include <sys/stat.h>
#include <unistd.h>
#include "archive/ArchivePath.h"
#include "archive/CPIOArchive.h"
#include "archive/FileReader.h"
#include "archive/GzipReader.h"
#include "archive/PbzxReader.h"
#include "archive/XARArchive.h"

static void fail(const std::string& what)
{
	throw std::runtime_error(what + ": " + strerror(errno));
}

namespace
{
// Writes below a directory it has just made. It only goes through directories it made itself
// and never opens what exists, so no link or earlier entry can lead a write elsewhere.
class Expansion
{
public:
	Expansion(const std::string& root) : m_root(root + "/")
	{
		m_umask = umask(0);
		umask(m_umask);
	}

	// The permissions of an entry, from the archive's mode if it records one
	mode_t entryMode(bool recorded, unsigned mode, mode_t otherwise) const
	{
		return recorded ? mode & 0777 : otherwise & ~m_umask;
	}

	// Its mode is set by finish(), when nothing has to be written into it any more
	void directory(const std::string& path, mode_t mode)
	{
		parents(path);
		if (!m_directories.count(path) && mkdir((m_root + path).c_str(), 0700) != 0)
			fail("Cannot create directory " + m_root + path);
		m_directories[path] = mode;
	}

	void file(const std::string& path, Reader* reader, mode_t mode)
	{
		parents(path);
		const std::string full = m_root + path;
		int fd = open(full.c_str(), O_CREAT | O_EXCL | O_WRONLY | O_NOFOLLOW, 0600);
		if (fd == -1)
			fail("Cannot create file " + full);
		std::unique_ptr<int, void (*)(int*)> closer(&fd, [](int* f) { if (*f != -1) close(*f); });

		char buffer[4096];
		const uint64_t length = reader ? reader->length() : 0;
		for (uint64_t done = 0; done < length;)
		{
			const int32_t count = std::min<uint64_t>(sizeof(buffer), length - done);
			if (reader->read(buffer, count, done) != count)
				throw std::runtime_error("Damaged package: " + path + " is cut short");
			if (write(fd, buffer, count) != count)
				fail("Cannot write " + full);
			done += count;
		}
		const bool modeSet = fchmod(fd, mode) == 0;
		const int result = close(fd);
		fd = -1;
		if (!modeSet || result != 0)
			fail("Cannot write " + full);
	}

	void link(const std::string& path, const std::string& target)
	{
		parents(path);
		if (symlink(target.c_str(), (m_root + path).c_str()) != 0)
			fail("Cannot create symlink " + m_root + path);
	}

	void finish()
	{
		// backwards, so that what is in a directory comes before the directory
		for (auto it = m_directories.rbegin(); it != m_directories.rend(); ++it)
		{
			if (chmod((m_root + it->first).c_str(), it->second) != 0)
				fail("Cannot set the mode of " + m_root + it->first);
		}
	}
private:
	// an archive need not list the directories its entries are in
	void parents(const std::string& path)
	{
		for (size_t slash = path.find('/'); slash != std::string::npos; slash = path.find('/', slash + 1))
		{
			const std::string parent = path.substr(0, slash);
			if (!m_directories.count(parent))
				directory(parent, entryMode(false, 0, 0777));
		}
	}

	std::string m_root;
	mode_t m_umask;
	std::map<std::string, mode_t> m_directories;
};
}

// Scripts is a cpio archive, usually compressed; it becomes a directory of the same name
static void unpackScripts(Expansion& out, const std::string& base, std::shared_ptr<Reader> data)
{
	if (data && GzipReader::isGzip(data))
		data.reset(new GzipReader(data));
	else if (data && PbzxReader::isPbzx(data))
		data.reset(new PbzxReader(data));

	out.directory(base, out.entryMode(false, 0, 0777));

	std::string name;
	struct stat st;
	std::shared_ptr<Reader> contents;
	bool any = false;

	if (data)
	{
		CPIOArchive cpio(data);
		while (cpio.next(name, st, contents))
		{
			any = true;
			if (name.empty() || name[0] == '/' || !isSafeArchivePath(name))
				throw std::runtime_error("Refusing to expand an entry outside the destination: " + name);

			// without the "." and empty components
			std::string path = base;
			for (size_t pos = 0, end; pos < name.length(); pos = end + 1)
			{
				end = std::min(name.find('/', pos), name.length());
				const std::string part = name.substr(pos, end - pos);
				if (!part.empty() && part != ".")
					path += "/" + part;
			}

			if (S_ISDIR(st.st_mode))
				out.directory(path, out.entryMode(true, st.st_mode, 0));
			else if (S_ISREG(st.st_mode))
				out.file(path, contents.get(), out.entryMode(true, st.st_mode, 0));
			else if (S_ISLNK(st.st_mode))
			{
				std::string target(st.st_size, '\0');
				if (st.st_size == 0 || contents->read(&target[0], st.st_size, 0) != st.st_size)
					throw std::runtime_error("Damaged package: cannot read the link " + path);
				out.link(path, target);
			}
			else
				throw std::runtime_error("Unsupported entry in Scripts: " + name);
		}
	}
	// pkgbuild's archives list at least "."
	if (!any)
		throw std::runtime_error("Damaged package: " + base + " is not a cpio archive");
}

void expandPackage(const char* package, const char* directory)
{
	std::unique_ptr<XARArchive> xar;
	std::vector<XARArchive::Entry> entries;

	// Everything that can tell a bad package apart comes before the directory is made
	try
	{
		struct stat st;
		if (stat(package, &st) != 0 || !S_ISREG(st.st_mode))
			throw std::runtime_error("not a file");
		xar.reset(new XARArchive(std::make_shared<FileReader>(package)));
		entries = xar->entries();
	}
	catch (const std::exception&)
	{
		throw std::runtime_error(std::string("Could not open package for expansion: ") + package);
	}

	if (mkdir(directory, 0777) != 0)
	{
		const int error = errno;
		throw std::runtime_error(std::string("Error encountered while creating ") + directory + ". Error "
				+ std::to_string(error) + ": " + strerror(error));
	}

	Expansion out(directory);
	for (const XARArchive::Entry& entry : entries)
	{
		std::string path;
		for (const std::string& name : entry.names)
		{
			if (name.empty() || name == "." || name == ".." || name.find('/') != std::string::npos)
				throw std::runtime_error("Refusing to expand an entry named '" + name + "'");
			path += (path.empty() ? "" : "/") + name;
		}

		if (entry.type == "directory")
			out.directory(path, out.entryMode(entry.hasMode, entry.mode, 0777));
		else if (entry.type == "file")
		{
			std::shared_ptr<Reader> data(xar->openEntry(entry));
			const std::string& name = entry.names.back();
			const size_t depth = entry.names.size();
			// only a component's Scripts, not a resource that happens to have the name
			const bool component = depth == 1 || (depth == 2 && entry.names[0].size() > 4
					&& entry.names[0].compare(entry.names[0].size() - 4, 4, ".pkg") == 0);

			if (name == "Scripts" && component)
				unpackScripts(out, path, data);
			else
				out.file(path, data.get(), out.entryMode(entry.hasMode, entry.mode, 0666));
		}
		else
			throw std::runtime_error("Unsupported entry in the package: " + path);
	}
	out.finish();
}
