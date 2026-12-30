/* What Mesa's files expect of ReactOS's debug messages: nothing is printed. New file, GPL-2.0-or-later. */
#pragma once
#define WINE_DEFAULT_DEBUG_CHANNEL(name) struct no_channel_##name
#define TRACE(...) ((void)0)
#define WARN(...) ((void)0)
#define FIXME(...) ((void)0)
#define ERR(...) ((void)0)
#define UNIMPLEMENTED ((void)0)
