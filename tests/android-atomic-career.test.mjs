// SPDX-License-Identifier: AGPL-3.0-only
// JVM fixture for the file read path and a real offline career transaction.
// No device, network, Android emulator, signing material or player profile is used.
import test from 'node:test'
import assert from 'node:assert/strict'
import {mkdtempSync, readFileSync, writeFileSync, existsSync, mkdirSync, rmSync} from 'node:fs'
import {join} from 'node:path'
import {tmpdir} from 'node:os'
import {spawnSync} from 'node:child_process'
import {career} from '../android/engine.mjs'

const source = readFileSync(new URL('../android/NightlineBridge.java',import.meta.url),'utf8').replaceAll('\r','')
function method(signature) {
  const start = source.indexOf(signature)
  assert.ok(start >= 0,signature)
  const end = source.indexOf('\n\t}',start)
  assert.ok(end>start)
  return source.slice(start,end+3)
}
const reader=method('private static String readCareer(')
const decoder=method('private static String read(InputStream')
const bridge=method('private void runCareer(')
const javaSource=String.raw`import java.io.*;
import java.nio.ByteBuffer;
import java.nio.charset.StandardCharsets;
import java.nio.file.*;

class RecoveryProbe {
    // Model the interrupted-write layout still accepted by AtomicFile.openRead.
    // All bytes, renames and missing-file errors use the actual file system.
    static final class AtomicFile {
        final File base,backup;
        final String scenario;
        int calls=0;
        AtomicFile(Path dir, String scenario) {
            this.base=dir.resolve("career.json").toFile();
            this.backup=new File(base.getPath()+".bak");
            this.scenario=scenario;
        }
        File getBaseFile(){ return base; }
        FileInputStream openRead() throws IOException {
            calls++;
            if(scenario.equals("cannot-open")) throw new FileNotFoundException("denied");
            if(scenario.equals("io-error")) throw new IOException("unreadable");
            if(scenario.equals("security")) throw new SecurityException("not readable");
            if(backup.exists() && !scenario.startsWith("restore-fails"))
                Files.move(backup.toPath(),base.toPath(),StandardCopyOption.REPLACE_EXISTING);
            if(scenario.equals("short-read")) return new FileInputStream(base) {
                public int read(byte[] b) throws IOException { throw new IOException("interrupted"); }
            };
            return new FileInputStream(base);
        }
    }
    __READER__
    __DECODER__
    public static void main(String[] args) throws Exception {
        for (int i=1;i<args.length;i++) {
            String mode=args[i];
            AtomicFile file=new AtomicFile(Paths.get(args[0],mode),mode);
            if(mode.equals("backup-only")){
                // The former base-file check skipped a recoverable backup.
                if(file.getBaseFile().exists() || !file.backup.exists()) throw new AssertionError();
            }
            String status;
            try {
                String data=readCareer(file,false);
                status=data.isEmpty() ? "new" : "loaded";
            } catch(IOException | SecurityException bad) {
                status="error";
            }
            if(file.calls!=1) throw new AssertionError("Expected exactly one openRead");
            System.out.println(mode+"="+status);
        }
    }
}
`.replace('__READER__',reader).replace('__DECODER__',decoder)

test('Android opens the atomic file first and keeps unreadable saves out of the write path',()=>{
  assert.match(bridge,/old = readCareer\(career, importing\);/)
  assert.doesNotMatch(bridge,/getBaseFile\(\)\.exists\(\)/)
  assert.ok(bridge.indexOf('new JSONObject(old)')<bridge.indexOf('NL.career('))
  assert.match(bridge,/catch \(IOException \| JSONException \| SecurityException error\)[\s\S]*?careerDone\(KEEP, careerError\("save"\)\);\s*return;/)
  const dir=mkdtempSync(join(tmpdir(),'nightline-career-'))
  try {
    const at=Date.UTC(2026,11,29,8)
    const initial=JSON.parse(career('',{op:'profile'},'fixture',at).data)
    initial.gold=16289
    const valid=JSON.stringify(initial)
    const broken=Buffer.from([0x7b,0xc3,0x28,0x7d])
    const scenarios={
      fresh:[null,null,'new'],
      existing:[valid,null,'loaded'],
      'backup-only':[null,valid,'loaded'],
      'partial-base':['{',valid,'loaded'],
      'cannot-open':[valid,null,'error'],
      'io-error':[valid,null,'error'],
      'short-read':[valid,null,'error'],
      security:[valid,null,'error'],
      'restore-fails':[null,valid,'error'],
      'restore-fails-both':[valid,valid,'error'],
      'empty-file':['',null,'error'],
      'whitespace':['  \n\t ',null,'error'],
      'html':['<html>',null,'error'],
      'invalid-utf8':[broken,null,'error'],
      'truncated':['{"gold":',null,'error'],
      'bad-json':['{broken}',null,'loaded'],
      'bad-shape':['{}',null,'loaded'],
      'pending-write':[null,null,'error']
    }
    for(const [name,[base,backup]] of Object.entries(scenarios)){
      const folder=join(dir,name);mkdirSync(folder)
      if(base!==null)writeFileSync(join(folder,'career.json'),base)
      if(backup!==null)writeFileSync(join(folder,'career.json.bak'),backup)
      if(name==='pending-write')writeFileSync(join(folder,'career.json.new'),valid)
    }
    const script=join(dir,'RecoveryProbe.java')
    writeFileSync(script,javaSource)
    const java=process.env.JAVA_HOME?join(process.env.JAVA_HOME,'bin','java'):'java'
    const proc=spawnSync(java,['-Dfile.encoding=UTF-8',script,dir,...Object.keys(scenarios)],{encoding:'utf8'})
    assert.equal(proc.status,0,proc.stderr||String(proc.error))
    const statuses=Object.fromEntries(proc.stdout.trim().split(/\r?\n/).map(line=>line.split('=')))
    for(const [name,[original,backup,expected]] of Object.entries(scenarios)){
      const file=join(dir,name,'career.json')
      assert.equal(statuses[name],expected,name)
      if(expected==='error'){
        if(original!==null)assert.deepEqual(readFileSync(file),Buffer.from(original),name)
        else assert.equal(existsSync(file),false,name)
        if(backup!==null)assert.equal(readFileSync(file+'.bak','utf8'),backup,name)
        if(name==='pending-write')assert.equal(readFileSync(file+'.new','utf8'),valid)
        continue
      }
      const old=expected==='loaded'?readFileSync(file,'utf8'):''
      if(backup!==null)assert.equal(old,backup)
      const result=career(old,{op:'profile'},'read',at)
      if(name==='bad-json'||name==='bad-shape'){
        assert.equal(result.error,'save')
        assert.equal(result.data,undefined)
        assert.equal(readFileSync(file,'utf8'),original)
      }else{
        assert.equal(result.error,undefined)
        assert.equal(JSON.parse(result.data).gold,name==='fresh'?5000:16289,name)
        if(backup!==null)assert.equal(existsSync(file+'.bak'),false)
      }
    }
    assert.equal(Object.keys(statuses).length,Object.keys(scenarios).length)
    console.log('File-backed save cases:',Object.keys(scenarios).length)
  } finally {
    rmSync(dir,{recursive:true,force:true})
  }
})
