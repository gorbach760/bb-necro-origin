// Files under mod_<mod id>/ are executed before the generic scripts/ phase.
// Class hooks registered here actually reach the base classes (the exact
// reason the death record hook in v3.0.0 never fired - it lived in scripts/
// and was registered after entity/tactical/actor was already created).
foreach (file in ::IO.enumerateFiles("mod_necromancy_origin/hooks"))
{
	::include(file);
}
