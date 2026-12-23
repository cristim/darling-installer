#ifndef XARARCHIVE_H
#define XARARCHIVE_H
#include "RandomAccessDirectory.h"
#include <memory>
#include <libxml/parser.h>
#include <libxml/xpath.h>
#include <stdint.h>

class XARArchive : public RandomAccessDirectory
{
public:
	// A file or directory of the table of contents, a directory before what is in it
	struct Entry
	{
		std::vector<std::string> names; // from the top of the archive
		std::string type;
		bool hasMode;
		unsigned mode;
		xmlNodePtr node;
	};
	std::vector<Entry> entries();
	// nullptr for an entry without data
	Reader* openEntry(const Entry& entry);

	XARArchive(std::shared_ptr<Reader> reader);
	virtual ~XARArchive();
	virtual Reader* openFile(const std::string& path) override;
	virtual std::vector<std::string> listFiles() override;
	bool containsFile(const std::string& path) override;
	bool fileMode(const std::string& path, unsigned& mode) override;
private:
	std::string xpathForPath(const std::string& path);
	Reader* openFile(xmlNodeSetPtr nodes);
	static void decompressTOC(const char* in, size_t inLength, char* out, size_t outLength);
	static int64_t extractXMLNumber(xmlXPathContextPtr context, const char* query);
	void loadTOC(const char* in, size_t inLength);
private:
	std::shared_ptr<Reader> m_reader;
	xmlDocPtr m_toc;
	xmlXPathContextPtr m_context;
	uint64_t m_heapStart;
};

#endif

