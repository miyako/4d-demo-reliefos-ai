// Whole-project compiler gate, run dataless with tool4d.
MESSAGES OFF
var $result : Object:=Compile project({targets: ["arm64_macOS_lib"; "x86_64_generic"]})
Folder("/PACKAGE/Evidence").create()
File("/PACKAGE/Evidence/compile.json").setText(JSON Stringify($result; *))
QUIT 4D  // the report carries the outcome
