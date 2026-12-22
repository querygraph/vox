const {main,roll,wait,home,log,chromium,path,fs,assert}=require('../film.cjs');
main(async id=>{const {p,dev,context,text,mark,pause,key,paste,type,command,snap,match,center,move,click,hide,finish,wide}=await roll(id,false,1100);
await type('sh mac-oxcaml.sh --typesec',49);await snap('sh');await pause(.76);await key('Enter');await match("To use the switch",30000);await pause(.72);await snap("compiled");await pause(.65);
await key("Control+l");await pause(.55);await paste('eval "$(opam env --switch=5.4.0+ox --set-switch)"');await pause(.82);await key('Enter');await pause(1.35);await type("ocamlopt.opt -version",52);await pause(.38);await key("Enter");await match("5.4.0+ox\nvox-start");await snap('version');await pause(.68);
await paste('docker version --format "Client {{.Client.Version}}   Server {{.Server.Version}}"');await pause(.96);await key('Enter');await match("Server 29");await pause(.45);await snap("server");await pause(.65);log((await text()).slice(0,390));
await finish()
})
