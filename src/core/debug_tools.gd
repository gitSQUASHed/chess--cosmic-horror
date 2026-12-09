class_name DebugTools
extends RefCounted
## Debug keys and on-screen debug text exist only in debug builds (running from the editor);
## exported release builds have neither.


static func enabled() -> bool:
	return OS.is_debug_build()
