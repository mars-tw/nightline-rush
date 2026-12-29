// SPDX-License-Identifier: AGPL-3.0-only
// Run with Node 24, JDK 17+ and GSON_JAR pointing to a local Gson 2.x jar.
// The Java methods below are extracted unchanged from the Android bridge.
// Gson adapts org.json for the desktop JVM. The file and JS engine are real.
import assert from 'node:assert/strict'
import {spawnSync} from 'node:child_process'
import {mkdtempSync, readFileSync, writeFileSync, mkdirSync, rmSync, existsSync} from 'node:fs'
import {join} from 'node:path'
import {tmpdir} from 'node:os'
import {career} from '../android/engine.mjs'

assert.ok(process.env.GSON_JAR && existsSync(process.env.GSON_JAR),'Set GSON_JAR to a local Gson jar')
const source=readFileSync(new URL('../android/NightlineBridge.java',import.meta.url),'utf8').replaceAll('\r','')
const implementation=['private static String readCareer(','private void runCareer(','private void save(','private static String careerError(','private static String read(InputStream'].map(name=>{
  const begin=source.indexOf(name)
  const end=source.indexOf('\n\t}',begin)
  assert.ok(begin>=0&&end>begin)
  return source.slice(begin,end+3)
}).join('\n')
const host=String.raw`import com.google.gson.*;
import java.io.*;
import java.nio.*;
import java.nio.file.*;
import java.nio.charset.StandardCharsets;
import java.util.UUID;
import java.util.function.Consumer;

class CareerImportProbe {
    static final int KEEP=0;
    static final String TAG="test";
    static class Log { static void w(String t,String m,Exception e){} }
    static class JSONException extends Exception {}
    static class JSONArray {
        private final JsonArray values;
        JSONArray(JsonArray array){ values=array; }
        int length(){ return values.size(); }
    }
    static class JSONObject {
        private final JsonObject object;
        JSONObject(String s) throws JSONException {
            try { object=JsonParser.parseString(s).getAsJsonObject(); }
            catch(RuntimeException e){ throw new JSONException(); }
        }
        static String quote(String value){ return new Gson().toJson(value); }
        String optString(String k){ return has(k)?object.get(k).getAsString():""; }
        boolean has(String k){ return object.has(k); }
        String getString(String k) throws JSONException {
            if (!has(k)) throw new JSONException();
            return object.get(k).getAsString();
        }
        int getInt(String k) throws JSONException {
            if (!has(k)) throw new JSONException();
            return object.get(k).getAsInt();
        }
        JSONArray getJSONArray(String k) throws JSONException {
            if (!has(k)||!object.get(k).isJsonArray()) throw new JSONException();
            return new JSONArray(object.getAsJsonArray(k));
        }
        public String toString(){ return object.toString(); }
    }
    static class AtomicFile {
        String mode;
        File base,backup,pending;
        AtomicFile(File folder,String mode){
            this.mode=mode; base=new File(folder,"save.json");
            backup=new File(base+".bak");pending=new File(base+".new");
        }
        File getBaseFile(){ return base; }
        FileInputStream openRead() throws IOException {
            if(mode.equals("unreadable"))throw new FileNotFoundException("permission denied");
            if(mode.equals("io-error"))throw new IOException("media");
            if(mode.equals("security"))throw new SecurityException("denied");
            if(backup.exists()&&!mode.startsWith("stuck"))
                Files.move(backup.toPath(),base.toPath(),StandardCopyOption.REPLACE_EXISTING);
            if(mode.equals("read-fails"))return new FileInputStream(base) {
                public int read(byte[] b)throws IOException {throw new IOException("read interrupted");}
            };
            return new FileInputStream(base);
        }
        FileOutputStream startWrite() throws IOException {
            starts++;
            if(mode.equals("start-fails"))throw new IOException("cannot write");
            if(mode.equals("partial-write"))return new FileOutputStream(pending){
                public void write(byte[] b)throws IOException{
                    super.write(b,0,Math.min(3,b.length));
                    throw new IOException("full");
                }
            };
            return new FileOutputStream(pending);
        }
        void finishWrite(FileOutputStream stream)throws IOException {
            stream.close();
            Files.move(pending.toPath(),base.toPath(),StandardCopyOption.REPLACE_EXISTING);
        }
        void failWrite(FileOutputStream stream)throws IOException{
            stream.close();
            Files.deleteIfExists(pending.toPath());
        }
        void delete(){ throw new AssertionError("Unexpected delete"); }
    }
    private AtomicFile career;
    private String node,scriptPath,result;
    private static int starts;
    private int calls;
    private void careerDone(int kind,String response){result=response;}
    private void call(String source,Consumer<String> callback) {
        try{
            calls++;
            Process p=new ProcessBuilder(node,scriptPath).redirectError(ProcessBuilder.Redirect.INHERIT).start();
            try(OutputStream out=p.getOutputStream()){out.write(source.getBytes(StandardCharsets.UTF_8));}
            String value=read(p.getInputStream());
            if(p.waitFor()!=0)throw new AssertionError("Engine failed");
            callback.accept(value);
        }catch(Exception e){throw new AssertionError(e);}
    }
    __METHODS__
    public static void main(String[] args)throws Exception{
        for(int i=3;i<args.length;i++){
            File folder=new File(args[0],args[i]);
            CareerImportProbe probe=new CareerImportProbe();
            probe.node=args[1];probe.scriptPath=args[2];
            probe.career=new AtomicFile(folder,args[i]);
            starts=0;
            probe.runCareer(new JSONObject(Files.readString(new File(folder,"request.json").toPath())),null);
            JsonObject evidence=new JsonObject();
            evidence.addProperty("starts",starts);
            evidence.addProperty("calls",probe.calls);
            evidence.add("result",JsonParser.parseString(probe.result));
            Files.writeString(new File(folder,"result.json").toPath(),evidence.toString());
        }
    }
}
`.replace('__METHODS__',implementation)
const folder=mkdtempSync(join(tmpdir(),'nightline-import-'))
try {
  const js=join(folder,'engine.mjs')
  writeFileSync(js,[
    'import {career} from '+JSON.stringify(new URL('../android/engine.mjs',import.meta.url).href),
    'import {readFileSync} from "node:fs"',
    'const text=readFileSync(0,"utf8");if(!text.startsWith("NL.career(")||!text.endsWith(")"))throw Error("bridge invocation")',
    'const args=JSON.parse("["+text.slice("NL.career(".length,-1)+"]")',
    'process.stdout.write(JSON.stringify(career(...args)))'
  ].join('\n'))
  const before=JSON.parse(career('',{op:'profile'},'prior',Date.now()).data)
  before.gold=8716
  const prior=JSON.stringify(before)
  const replacement=JSON.stringify({...before,gold:9209})
  const restore={op:'import',save:replacement}
  const broken='{broken}'
  const cases=[
    ['new',null,restore,'ok'],
    ['valid',prior,restore,'ok'],
    ['empty','',restore,'ok'],
    ['spaces',' \n\t ',restore,'ok'],
    ['truncated','{"gold":',restore,'ok'],
    ['invalid-json',broken,restore,'ok'],
    ['empty-object','{}',restore,'ok'],
    ['restored-backup',null,restore,'ok',broken],
    ['failed-import',prior,{op:'import',save:'{'},'backup'],
    ['bad-import-into-broken',broken,{op:'import',save:'{}'},'backup'],
    ['bad-import-into-empty','',{op:'import',save:'{}'},'backup'],
    ['bad-import-after-recovery',null,{op:'import',save:'{}'},'backup',prior],
    ['missing-daily','{}',{op:'import',save:JSON.stringify({...before,daily:null})},'backup'],
    ['profile-empty','',{op:'profile'},'save'],
    ['profile-damaged',broken,{op:'profile'},'save'],
    ['profile-invalid','{}',{op:'profile'},'save'],
    ['bad-op',broken,{op:'Import',save:replacement},'save'],
    ['export-empty','',{op:'export'},'save'],
    ['io-error',prior,restore,'save'],
    ['security',prior,restore,'save'],
    ['unreadable',prior,restore,'save'],
    ['read-fails',prior,restore,'save'],
    ['stuck',null,restore,'save',prior],
    ['stuck-both',broken,restore,'save',prior],
    ['new-file-pending',null,restore,'save',null,prior],
    ['new-and-base',broken,restore,'save',null,prior],
    ['partial-write',broken,restore,'space'],
    ['start-fails',prior,restore,'space']
  ]
  for(const [mode,old,request,,bak,pending]of cases){
    const dir=join(folder,mode);mkdirSync(dir)
    if(old!=null)writeFileSync(join(dir,'save.json'),old)
    if(bak!=null)writeFileSync(join(dir,'save.json.bak'),bak)
    if(pending!=null)writeFileSync(join(dir,'save.json.new'),pending)
    writeFileSync(join(dir,'request.json'),JSON.stringify(request))
  }
  const file=join(folder,'CareerImportProbe.java')
  writeFileSync(file,host)
  const jdk=process.env.JAVA_HOME?join(process.env.JAVA_HOME,'bin','java'):'java'
  const proof=spawnSync(jdk,['-Dfile.encoding=UTF-8','--class-path',process.env.GSON_JAR,file,folder,process.execPath,js,...cases.map(c=>c[0])],{encoding:'utf8'})
  assert.equal(proof.status,0,proof.stderr||String(proof.error))
  for(const [mode,old,,expected,bak,pending]of cases){
    const path=join(folder,mode,'save.json')
    const read=p=>existsSync(p)?readFileSync(p,'utf8'):null
    const {result,starts,calls}=JSON.parse(readFileSync(join(folder,mode,'result.json'),'utf8'))
    assert.equal(result.payload.error||'ok',expected,mode)
    assert.equal(calls,expected==='save'?0:1,mode)
    assert.equal(starts,['ok','space'].includes(expected)?1:0,mode)
    if(expected==='ok')assert.equal(JSON.parse(read(path)).gold,9209,mode)
    else assert.equal(read(path),mode==='bad-import-after-recovery'?bak:old,mode)
    if(mode.startsWith('stuck'))assert.equal(read(path+'.bak'),bak)
    assert.equal(read(path+'.new'),pending??null,mode)
    console.log(mode,expected,'engine',calls,'writes',starts)
  }
  console.log('Java bridge + offline import checks:',cases.length)
} finally {
  rmSync(folder,{force:true,recursive:true})
}
