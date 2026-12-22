const {main,roll,wait,home,log,chromium,path,fs,assert}=require('../film.cjs');
main(async id=>{const {p,dev,context,text,mark,pause,key,paste,type,command,snap,match,center,move,click,hide,finish,wide}=await roll(id,false,1100);
const enter=async(line,slow=false)=>{if(slow)await type(line,45);else await paste(line);await pause(.55);await key("Enter");await pause(.37)}
await enter('mkdir -p "$HOME/vox-start"')
await enter('cd "$HOME/vox-start"')
await enter("curl -fL https://querygraph.github.io/vox/0.7.1/mac-oxcaml.sh -o mac-oxcaml.sh")
await match('100 ',20000);await pause(.8);
assert.equal(fs.readFileSync(home+'/vox-start/mac-oxcaml.sh','utf8'),fs.readFileSync(process.env.HOME+'/src/vox/docs/start/mac-oxcaml.sh','utf8'))
await type("sh mac-oxcaml.sh --typesec",68);await pause(.7);await snap("typesec-flag");await pause(.7);await key("Enter")
await match("To use the switch",80000);await pause(.6);
await enter('eval "$(opam env --switch=5.4.0+ox --set-switch)"')
await enter('ocamlopt.opt -version',true);await pause(.45);await snap("version")
await enter('docker version --format "Client {{.Client.Version}}   Server {{.Server.Version}}"')
await match('Server 29');await pause(.65);await snap('engine');log((await text()).slice(-850))
await key('Control+l');await pause(.65);await enter('ocamlopt.opt -version',true);await pause(.5)
await enter('docker version --format "Client {{.Client.Version}}   Server {{.Server.Version}}"')
await match('Server 29');await pause(.65);await snap('ready');await pause(.8);
await key('Meta+j');await pause(.6)
await finish()
})
