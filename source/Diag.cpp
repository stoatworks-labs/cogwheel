#include "Diag.h"

#include <cstdlib>
#include <ctime>
#include <fstream>
#include <mutex>

#if defined( _WIN32 )
	#include <windows.h>
#else
	#include <cerrno>
	#include <sys/stat.h>
#endif

namespace cogwheel::diag
{
namespace
{
constexpr const char* kAppName = "cogwheel";

std::mutex g_mutex;
std::string g_path;
bool g_ready  = false;///< init() has been called: logging is wanted
bool g_opened = false;///< the folder exists and the build line is written

std::string environmentVariable( const char* name )
{
	const char* value = std::getenv( name );
	return value ? std::string( value ) : std::string();
}

std::string homeDirectory()
{
#if defined( _WIN32 )
	std::string local = environmentVariable( "LOCALAPPDATA" );
	if( !local.empty() )
		return local;
	return environmentVariable( "USERPROFILE" );
#else
	return environmentVariable( "HOME" );
#endif
}

/// Same locations the rest of the fleet uses, so one folder holds everything.
std::string logDirectory()
{
	const std::string override_ = environmentVariable( "COGWHEEL_LOG_DIR" );
	if( !override_.empty() )
		return override_;

	const std::string home = homeDirectory();
#if defined( _WIN32 )
	return home + "\\" + kAppName + "\\logs";
#elif defined( __APPLE__ )
	return home + "/Library/Logs/" + kAppName;
#else
	const std::string state = environmentVariable( "XDG_STATE_HOME" );
	return ( state.empty() ? home + "/.local/state" : state ) + "/" + kAppName + "/logs";
#endif
}

void createDirectories( const std::string& path )
{
#if defined( _WIN32 )
	std::string partial;
	for( char c : path )
	{
		partial += c;
		if( c == '\\' || c == '/' )
			CreateDirectoryA( partial.c_str(), nullptr );
	}
	CreateDirectoryA( path.c_str(), nullptr );
#else
	// mkdir(2) for each level, never `system( "mkdir -p ..." )`. This runs in
	// the first constructor of the process -- Arena's startup scan, and again
	// whenever the bundle is reloaded -- and spawning a shell there took 4 ms
	// of a constructor that must take microseconds (`cgtest --construct`). It
	// also handed the shell a path that a quote in $HOME would have broken.
	for( size_t slash = path.find( '/', 1 ); ; slash = path.find( '/', slash + 1 ) )
	{
		const std::string partial = slash == std::string::npos ? path : path.substr( 0, slash );
		if( !partial.empty() && ::mkdir( partial.c_str(), 0755 ) != 0 && errno != EEXIST )
			return;//the log quietly goes nowhere, as it did when mkdir -p failed
		if( slash == std::string::npos )
			return;
	}
#endif
}

std::string timestamp( const char* format )
{
	const std::time_t now = std::time( nullptr );
	std::tm local {};
#if defined( _WIN32 )
	localtime_s( &local, &now );
#else
	localtime_r( &now, &local );
#endif
	char buffer[ 64 ] {};
	std::strftime( buffer, sizeof( buffer ), format, &local );
	return buffer;
}

/// Under g_mutex. One line, appended.
void appendLocked( const char* level, const std::string& message )
{
	// Opened and closed per line rather than held open. An effect logs a
	// handful of lines per session, and a plugin holding a file handle open
	// for the life of the host is a worse trade than the open() cost. It also
	// means nothing is buffered when the host exits.
	std::ofstream file( g_path, std::ios::app );
	if( !file )
		return;
	file << timestamp( "%Y-%m-%dT%H:%M:%S" ) << " " << level << " " << kAppName << ": " << message
		 << std::endl;
}

/// Under g_mutex. The folder, the file's name and the build line, the first
/// time anything is actually written -- and not in init(), which a
/// constructor calls. See init().
void openLocked()
{
	if( g_opened )
		return;
	g_opened = true;

	const std::string directory = logDirectory();
	createDirectories( directory );
#if defined( _WIN32 )
	g_path = directory + "\\" + kAppName + "." + timestamp( "%Y-%m-%d" ) + ".log";
#else
	g_path = directory + "/" + kAppName + "." + timestamp( "%Y-%m-%d" ) + ".log";
#endif
	appendLocked( "INFO ", std::string( "plugin loaded build=" ) + __DATE__ + " " + __TIME__ );
}

void write( const char* level, const std::string& message )
{
	std::lock_guard<std::mutex> lock( g_mutex );
	if( !g_ready )
		return;
	openLocked();
	appendLocked( level, message );
}
} // namespace

void init()
{
	// Cheap on purpose: the plugin's constructor calls this, and a constructor
	// must take microseconds. Arena 7.29 builds a new instance while another
	// thread deinitialises the plugin, and the SDK reads its prototype straight
	// after the constructor returns, unlocked -- a slow one is overtaken and
	// Arena crashes (Spasis). Creating the folder, naming the file (the first
	// localtime loads the time zone) and writing the build line cost half a
	// millisecond on a warm Mac, and four with the shell `mkdir -p` this used to
	// spawn, so all of it waits for the first line there is to write.
	// `cgtest --construct`.
	std::lock_guard<std::mutex> lock( g_mutex );
	g_ready = true;
}

void info( const std::string& message )
{
	write( "INFO ", message );
}

void warn( const std::string& message )
{
	write( "WARN ", message );
}

void error( const std::string& message )
{
	write( "ERROR", message );
}

std::string logPath()
{
	std::lock_guard<std::mutex> lock( g_mutex );
	if( g_ready )
		openLocked();
	return g_path;
}

} // namespace cogwheel::diag
