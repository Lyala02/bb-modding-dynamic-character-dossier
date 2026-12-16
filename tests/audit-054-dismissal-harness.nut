// Run the complete native chain with the installed game's decrypted bytecode for
// the character screen and skill container. Source/function/local names must
// survive their actual compiled metadata for the witnessed removal to succeed.
local root=vargv[0];
::loadfile(root+"/tests/former-brothers-harness.nut").call(getroottable(),root,"compiled");
